import CoreGraphics
import Foundation
import SQLite3

public enum SQLiteRepositoryError: LocalizedError {
    case openDatabase(String)
    case prepareStatement(String)
    case executeStatement(String)

    public var errorDescription: String? {
        switch self {
        case .openDatabase(let msg): "Error al abrir base de datos local: \(msg)"
        case .prepareStatement(let msg): "Error al preparar consulta SQL: \(msg)"
        case .executeStatement(let msg): "Error al ejecutar consulta SQL: \(msg)"
        }
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Wrapper Sendable del puntero SQLite; su ciclo de vida y acceso están serializados por `SQLiteLocalRepository`.
private final class SQLiteConnectionHandle: @unchecked Sendable {
    let pointer: OpaquePointer?

    init(_ pointer: OpaquePointer?) {
        self.pointer = pointer
    }

    deinit {
        if let pointer {
            sqlite3_close(pointer)
        }
    }
}

/// Repositorio local persistente sobre SQLite 3 nativo con migraciones versionadas
/// y protección de archivo iOS (`completeUnlessOpen`).
public actor SQLiteLocalRepository: LocalRepositoryProtocol {
    private let handle: SQLiteConnectionHandle
    private var db: OpaquePointer? { handle.pointer }
    private let databaseURL: URL
    private let defaults = UserDefaults.standard
    private let onboardingDefaultsKey = "com.externaldesk.onboarding.completed"

    public init(databaseURL: URL? = nil) throws {
        if let databaseURL {
            self.databaseURL = databaseURL
        } else {
            let supportDir = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let appFolder = supportDir.appendingPathComponent("ExternalDesk", isDirectory: true)
            try FileManager.default.createDirectory(at: appFolder, withIntermediateDirectories: true)
            self.databaseURL = appFolder.appendingPathComponent("externaldesk.sqlite")
        }

        var pointer: OpaquePointer?
        if sqlite3_open_v2(
            self.databaseURL.path,
            &pointer,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE,
            nil
        ) != SQLITE_OK {
            let err = pointer.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite open error"
            sqlite3_close(pointer)
            throw SQLiteRepositoryError.openDatabase(err)
        }
        self.handle = SQLiteConnectionHandle(pointer)

        if !self.databaseURL.path.contains(":memory:") {
            try? (self.databaseURL as NSURL).setResourceValue(
                URLFileProtection.completeUnlessOpen,
                forKey: .fileProtectionKey
            )
        }

        try Self.runMigrations(on: pointer)
        try Self.seedInitialDataIfEmpty(on: pointer)
    }

    // MARK: - Migrations & Seed

    private static func runMigrations(on db: OpaquePointer?) throws {
        let ddl = """
        pragma foreign_keys = on;
        create table if not exists schema_migrations (
          version integer primary key,
          applied_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );
        create table if not exists display_profiles (
          id text primary key,
          screen_identifier text not null unique,
          display_name text not null,
          scale_factor real not null default 1.0 check (scale_factor between 0.5 and 3.0),
          overscan_inset real not null default 0.0 check (overscan_inset between 0.0 and 80.0),
          target_fps integer not null default 60 check (target_fps in (30, 60, 120)),
          orientation text not null default 'landscape' check (orientation in ('landscape', 'portrait')),
          wallpaper_id text not null default 'slate_horizon',
          status_bar_visible integer not null default 1 check (status_bar_visible in (0, 1)),
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );
        create index if not exists idx_display_profiles_screen on display_profiles (screen_identifier);

        create table if not exists peripheral_configs (
          id text primary key,
          profile_key text not null unique default 'default',
          trackpad_sensitivity real not null default 1.6 check (trackpad_sensitivity between 0.5 and 5.0),
          natural_scrolling integer not null default 1 check (natural_scrolling in (0, 1)),
          tap_to_click integer not null default 1 check (tap_to_click in (0, 1)),
          oled_dark_trackpad integer not null default 1 check (oled_dark_trackpad in (0, 1)),
          cursor_size real not null default 1.0 check (cursor_size between 0.75 and 2.5),
          cursor_style text not null default 'classic_arrow' check (cursor_style in ('classic_arrow', 'minimal_dot', 'high_contrast')),
          adblock_enabled integer not null default 1 check (adblock_enabled in (0, 1)),
          mic_enabled integer not null default 0 check (mic_enabled in (0, 1)),
          camera_enabled integer not null default 0 check (camera_enabled in (0, 1)),
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );

        create table if not exists desktop_windows (
          id text primary key,
          kind text not null check (kind in ('browser', 'files', 'web_app', 'pdf_viewer', 'office_viewer', 'notes', 'calculator', 'calendar', 'photos', 'media_player', 'desktop_settings', 'app_drawer', 'utility')),
          title text not null,
          frame_x real not null default 80.0,
          frame_y real not null default 60.0,
          frame_width real not null default 960.0 check (frame_width >= 280.0),
          frame_height real not null default 640.0 check (frame_height >= 220.0),
          z_index integer not null default 0,
          is_minimized integer not null default 0 check (is_minimized in (0, 1)),
          is_maximized integer not null default 0 check (is_maximized in (0, 1)),
          active_tab_id text,
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );
        create index if not exists idx_desktop_windows_z_index on desktop_windows (is_minimized, z_index);

        create table if not exists browser_tabs (
          id text primary key,
          window_id text not null references desktop_windows(id) on delete cascade,
          tab_index integer not null check (tab_index >= 0),
          url text not null default 'about:blank',
          title text not null default 'Nueva pestaña',
          favicon_url text,
          is_desktop_mode integer not null default 1 check (is_desktop_mode in (0, 1)),
          last_visited_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          unique (window_id, tab_index)
        );
        create index if not exists idx_browser_tabs_window on browser_tabs (window_id, tab_index);

        create table if not exists bookmarks (
          id text primary key,
          title text not null,
          url text not null,
          icon_name text not null default 'globe',
          show_in_bookmarks_bar integer not null default 1 check (show_in_bookmarks_bar in (0, 1)),
          pinned_to_dock integer not null default 0 check (pinned_to_dock in (0, 1)),
          sort_order integer not null default 0,
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );
        create index if not exists idx_bookmarks_dock on bookmarks (pinned_to_dock, sort_order);

        create table if not exists download_items (
          id text primary key,
          tab_id text references browser_tabs(id) on delete set null,
          filename text not null,
          source_url text not null,
          local_relative_path text not null,
          size_bytes integer not null default 0 check (size_bytes >= 0),
          status text not null default 'downloading' check (status in ('downloading', 'completed', 'failed', 'cancelled')),
          progress real not null default 0.0 check (progress between 0.0 and 1.0),
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );
        create index if not exists idx_download_items_status_created on download_items (status, created_at desc);

        create table if not exists entitlement_cache (
          id text primary key,
          product_id text not null unique,
          tier text not null check (tier in ('free_trial', 'weekly', 'yearly', 'lifetime', 'none')),
          status text not null check (status in ('active', 'expired', 'revoked', 'billing_retry')),
          price_cents integer not null default 0 check (price_cents >= 0),
          currency text not null default 'EUR' check (length(currency) = 3),
          latest_transaction_id text,
          expires_at text,
          last_verified_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          created_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
          updated_at text not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        );
        create index if not exists idx_entitlement_cache_status on entitlement_cache (status, expires_at);

        insert or ignore into schema_migrations (version) values (1);
        """

        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, ddl, nil, nil, &errMsg) != SQLITE_OK {
            let text = errMsg.map { String(cString: $0) } ?? "Migration error"
            sqlite3_free(errMsg)
            throw SQLiteRepositoryError.executeStatement(text)
        }
    }

    private static func seedInitialDataIfEmpty(on db: OpaquePointer?) throws {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, "select count(*) from bookmarks;", -1, &stmt, nil) == SQLITE_OK,
              sqlite3_step(stmt) == SQLITE_ROW else {
            return
        }
        let count = sqlite3_column_int(stmt, 0)
        guard count == 0 else { return }

        let windowID = UUID().uuidString
        let tabID = UUID().uuidString
        let seedSQL = """
        insert into desktop_windows (id, kind, title, frame_x, frame_y, frame_width, frame_height, z_index, active_tab_id)
        values ('\(windowID)', 'browser', 'Navegador Escritorio', 90, 54, 1020, 660, 1, '\(tabID)');

        insert into browser_tabs (id, window_id, tab_index, url, title)
        values ('\(tabID)', '\(windowID)', 0, 'https://duckduckgo.com', 'Buscador Escritorio');

        insert into bookmarks (id, title, url, icon_name, show_in_bookmarks_bar, pinned_to_dock, sort_order) values
        ('\(UUID().uuidString)', 'Buscador', 'https://duckduckgo.com', 'magnifyingglass', 1, 0, 0),
        ('\(UUID().uuidString)', 'Wikipedia', 'https://www.wikipedia.org', 'book.closed.fill', 1, 1, 1),
        ('\(UUID().uuidString)', 'Vídeo Web', 'https://www.youtube.com', 'play.rectangle.fill', 1, 1, 2),
        ('\(UUID().uuidString)', 'Docs Web', 'https://docs.google.com', 'doc.text.fill', 1, 1, 3),
        ('\(UUID().uuidString)', 'Reuniones', 'https://meet.google.com', 'video.fill', 1, 1, 4);
        """
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, seedSQL, nil, nil, &errMsg) != SQLITE_OK {
            let text = errMsg.map { String(cString: $0) } ?? "Seed error"
            sqlite3_free(errMsg)
            throw SQLiteRepositoryError.executeStatement(text)
        }
    }

    // MARK: - Display Profile

    public func loadDisplayProfile(screenIdentifier: String) async throws -> DisplayProfile {
        let sql = """
        select id, screen_identifier, display_name, scale_factor, overscan_inset,
               target_fps, orientation, wallpaper_id, status_bar_visible
        from display_profiles where screen_identifier = ? limit 1;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, screenIdentifier, -1, sqliteTransient)

        if sqlite3_step(stmt) == SQLITE_ROW {
            return DisplayProfile(
                id: UUID(uuidString: colText(stmt, 0)) ?? UUID(),
                screenIdentifier: colText(stmt, 1),
                displayName: colText(stmt, 2),
                scaleFactor: sqlite3_column_double(stmt, 3),
                overscanInset: sqlite3_column_double(stmt, 4),
                targetFPS: Int(sqlite3_column_int(stmt, 5)),
                orientation: DisplayOrientation(rawValue: colText(stmt, 6)) ?? .landscape,
                wallpaper: DesktopWallpaper(rawValue: colText(stmt, 7)) ?? .slateHorizon,
                statusBarVisible: sqlite3_column_int(stmt, 8) == 1
            )
        }

        let created = DisplayProfile(screenIdentifier: screenIdentifier)
        try await saveDisplayProfile(created)
        return created
    }

    public func saveDisplayProfile(_ profile: DisplayProfile) async throws {
        let sql = """
        insert into display_profiles (
          id, screen_identifier, display_name, scale_factor, overscan_inset,
          target_fps, orientation, wallpaper_id, status_bar_visible, updated_at
        ) values (?, ?, ?, ?, ?, ?, ?, ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        on conflict(screen_identifier) do update set
          display_name = excluded.display_name,
          scale_factor = excluded.scale_factor,
          overscan_inset = excluded.overscan_inset,
          target_fps = excluded.target_fps,
          orientation = excluded.orientation,
          wallpaper_id = excluded.wallpaper_id,
          status_bar_visible = excluded.status_bar_visible,
          updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now');
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, profile.id.uuidString, -1, sqliteTransient)
        sqlite3_bind_text(stmt, 2, profile.screenIdentifier, -1, sqliteTransient)
        sqlite3_bind_text(stmt, 3, profile.displayName, -1, sqliteTransient)
        sqlite3_bind_double(stmt, 4, profile.scaleFactor)
        sqlite3_bind_double(stmt, 5, profile.overscanInset)
        sqlite3_bind_int(stmt, 6, Int32(profile.targetFPS))
        sqlite3_bind_text(stmt, 7, profile.orientation.rawValue, -1, sqliteTransient)
        sqlite3_bind_text(stmt, 8, profile.wallpaper.rawValue, -1, sqliteTransient)
        sqlite3_bind_int(stmt, 9, profile.statusBarVisible ? 1 : 0)
        try stepDone(stmt)
    }

    // MARK: - Peripheral Config

    public func loadPeripheralConfig() async throws -> PeripheralConfig {
        let sql = """
        select id, trackpad_sensitivity, natural_scrolling, tap_to_click, oled_dark_trackpad,
               cursor_size, cursor_style, adblock_enabled, mic_enabled, camera_enabled
        from peripheral_configs where profile_key = 'default' limit 1;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        if sqlite3_step(stmt) == SQLITE_ROW {
            return PeripheralConfig(
                id: UUID(uuidString: colText(stmt, 0)) ?? UUID(),
                trackpadSensitivity: sqlite3_column_double(stmt, 1),
                naturalScrolling: sqlite3_column_int(stmt, 2) == 1,
                tapToClick: sqlite3_column_int(stmt, 3) == 1,
                oledDarkTrackpad: sqlite3_column_int(stmt, 4) == 1,
                cursorSize: sqlite3_column_double(stmt, 5),
                cursorStyle: CursorStyleOption(rawValue: colText(stmt, 6)) ?? .classicArrow,
                adBlockEnabled: sqlite3_column_int(stmt, 7) == 1,
                micEnabled: sqlite3_column_int(stmt, 8) == 1,
                cameraEnabled: sqlite3_column_int(stmt, 9) == 1
            )
        }

        let created = PeripheralConfig()
        try await savePeripheralConfig(created)
        return created
    }

    public func savePeripheralConfig(_ config: PeripheralConfig) async throws {
        let sql = """
        insert into peripheral_configs (
          id, profile_key, trackpad_sensitivity, natural_scrolling, tap_to_click,
          oled_dark_trackpad, cursor_size, cursor_style, adblock_enabled, mic_enabled,
          camera_enabled, updated_at
        ) values (?, 'default', ?, ?, ?, ?, ?, ?, ?, ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        on conflict(profile_key) do update set
          trackpad_sensitivity = excluded.trackpad_sensitivity,
          natural_scrolling = excluded.natural_scrolling,
          tap_to_click = excluded.tap_to_click,
          oled_dark_trackpad = excluded.oled_dark_trackpad,
          cursor_size = excluded.cursor_size,
          cursor_style = excluded.cursor_style,
          adblock_enabled = excluded.adblock_enabled,
          mic_enabled = excluded.mic_enabled,
          camera_enabled = excluded.camera_enabled,
          updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now');
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, config.id.uuidString, -1, sqliteTransient)
        sqlite3_bind_double(stmt, 2, config.trackpadSensitivity)
        sqlite3_bind_int(stmt, 3, config.naturalScrolling ? 1 : 0)
        sqlite3_bind_int(stmt, 4, config.tapToClick ? 1 : 0)
        sqlite3_bind_int(stmt, 5, config.oledDarkTrackpad ? 1 : 0)
        sqlite3_bind_double(stmt, 6, config.cursorSize)
        sqlite3_bind_text(stmt, 7, config.cursorStyle.rawValue, -1, sqliteTransient)
        sqlite3_bind_int(stmt, 8, config.adBlockEnabled ? 1 : 0)
        sqlite3_bind_int(stmt, 9, config.micEnabled ? 1 : 0)
        sqlite3_bind_int(stmt, 10, config.cameraEnabled ? 1 : 0)
        try stepDone(stmt)
    }

    // MARK: - Windows & Tabs

    public func loadWindows() async throws -> [DesktopWindow] {
        let sql = """
        select id, kind, title, frame_x, frame_y, frame_width, frame_height,
               z_index, is_minimized, is_maximized, active_tab_id
        from desktop_windows order by z_index asc;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        var result: [DesktopWindow] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let activeID = colOptionalText(stmt, 10).flatMap(UUID.init(uuidString:))
            result.append(
                DesktopWindow(
                    id: UUID(uuidString: colText(stmt, 0)) ?? UUID(),
                    kind: WindowKind(rawValue: colText(stmt, 1)) ?? .browser,
                    title: colText(stmt, 2),
                    frame: CGRect(
                        x: sqlite3_column_double(stmt, 3),
                        y: sqlite3_column_double(stmt, 4),
                        width: sqlite3_column_double(stmt, 5),
                        height: sqlite3_column_double(stmt, 6)
                    ),
                    zIndex: Int(sqlite3_column_int(stmt, 7)),
                    isMinimized: sqlite3_column_int(stmt, 8) == 1,
                    isMaximized: sqlite3_column_int(stmt, 9) == 1,
                    activeTabID: activeID
                )
            )
        }
        return result
    }

    public func saveWindows(_ windows: [DesktopWindow]) async throws {
        try executeTransaction {
            let deleteStmt = try prepare("delete from desktop_windows;")
            defer { sqlite3_finalize(deleteStmt) }
            try stepDone(deleteStmt)

            let insertSQL = """
            insert into desktop_windows (
              id, kind, title, frame_x, frame_y, frame_width, frame_height,
              z_index, is_minimized, is_maximized, active_tab_id
            ) values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            for w in windows {
                let stmt = try prepare(insertSQL)
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_text(stmt, 1, w.id.uuidString, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 2, w.kind.rawValue, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 3, w.title, -1, sqliteTransient)
                sqlite3_bind_double(stmt, 4, w.frame.origin.x)
                sqlite3_bind_double(stmt, 5, w.frame.origin.y)
                sqlite3_bind_double(stmt, 6, max(280, w.frame.size.width))
                sqlite3_bind_double(stmt, 7, max(220, w.frame.size.height))
                sqlite3_bind_int(stmt, 8, Int32(w.zIndex))
                sqlite3_bind_int(stmt, 9, w.isMinimized ? 1 : 0)
                sqlite3_bind_int(stmt, 10, w.isMaximized ? 1 : 0)
                if let activeID = w.activeTabID?.uuidString {
                    sqlite3_bind_text(stmt, 11, activeID, -1, sqliteTransient)
                } else {
                    sqlite3_bind_null(stmt, 11)
                }
                try stepDone(stmt)
            }
        }
    }

    public func loadTabs() async throws -> [BrowserTab] {
        let sql = """
        select id, window_id, tab_index, url, title, is_desktop_mode
        from browser_tabs order by tab_index asc;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        var result: [BrowserTab] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let windowID = UUID(uuidString: colText(stmt, 1)),
                  let url = URL(string: colText(stmt, 3)) else { continue }
            result.append(
                BrowserTab(
                    id: UUID(uuidString: colText(stmt, 0)) ?? UUID(),
                    windowID: windowID,
                    tabIndex: Int(sqlite3_column_int(stmt, 2)),
                    url: url,
                    title: colText(stmt, 4),
                    isDesktopMode: sqlite3_column_int(stmt, 5) == 1
                )
            )
        }
        return result
    }

    public func saveTabs(_ tabs: [BrowserTab]) async throws {
        try executeTransaction {
            let deleteStmt = try prepare("delete from browser_tabs;")
            defer { sqlite3_finalize(deleteStmt) }
            try stepDone(deleteStmt)

            let insertSQL = """
            insert into browser_tabs (id, window_id, tab_index, url, title, is_desktop_mode)
            values (?, ?, ?, ?, ?, ?);
            """
            for t in tabs {
                let stmt = try prepare(insertSQL)
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_text(stmt, 1, t.id.uuidString, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 2, t.windowID.uuidString, -1, sqliteTransient)
                sqlite3_bind_int(stmt, 3, Int32(t.tabIndex))
                sqlite3_bind_text(stmt, 4, t.url.absoluteString, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 5, t.title, -1, sqliteTransient)
                sqlite3_bind_int(stmt, 6, t.isDesktopMode ? 1 : 0)
                try stepDone(stmt)
            }
        }
    }

    // MARK: - Bookmarks & Downloads

    public func loadBookmarks() async throws -> [Bookmark] {
        let sql = """
        select id, title, url, icon_name, show_in_bookmarks_bar, pinned_to_dock, sort_order
        from bookmarks order by sort_order asc;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        var result: [Bookmark] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let url = URL(string: colText(stmt, 2)) else { continue }
            result.append(
                Bookmark(
                    id: UUID(uuidString: colText(stmt, 0)) ?? UUID(),
                    title: colText(stmt, 1),
                    url: url,
                    symbolName: colText(stmt, 3),
                    showInBookmarksBar: sqlite3_column_int(stmt, 4) == 1,
                    pinnedToDock: sqlite3_column_int(stmt, 5) == 1,
                    sortOrder: Int(sqlite3_column_int(stmt, 6))
                )
            )
        }
        return result
    }

    public func saveBookmarks(_ bookmarks: [Bookmark]) async throws {
        try executeTransaction {
            let deleteStmt = try prepare("delete from bookmarks;")
            defer { sqlite3_finalize(deleteStmt) }
            try stepDone(deleteStmt)

            let insertSQL = """
            insert into bookmarks (id, title, url, icon_name, show_in_bookmarks_bar, pinned_to_dock, sort_order)
            values (?, ?, ?, ?, ?, ?, ?);
            """
            for b in bookmarks {
                let stmt = try prepare(insertSQL)
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_text(stmt, 1, b.id.uuidString, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 2, b.title, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 3, b.url.absoluteString, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 4, b.symbolName, -1, sqliteTransient)
                sqlite3_bind_int(stmt, 5, b.showInBookmarksBar ? 1 : 0)
                sqlite3_bind_int(stmt, 6, b.pinnedToDock ? 1 : 0)
                sqlite3_bind_int(stmt, 7, Int32(b.sortOrder))
                try stepDone(stmt)
            }
        }
    }

    public func loadDownloads() async throws -> [DownloadItem] {
        let sql = """
        select id, tab_id, filename, source_url, local_relative_path, size_bytes, status, progress
        from download_items order by created_at desc;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        var result: [DownloadItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let url = URL(string: colText(stmt, 3)) else { continue }
            result.append(
                DownloadItem(
                    id: UUID(uuidString: colText(stmt, 0)) ?? UUID(),
                    tabID: colOptionalText(stmt, 1).flatMap(UUID.init(uuidString:)),
                    filename: colText(stmt, 2),
                    sourceURL: url,
                    localRelativePath: colText(stmt, 4),
                    sizeBytes: sqlite3_column_int64(stmt, 5),
                    status: DownloadStatus(rawValue: colText(stmt, 6)) ?? .failed,
                    progress: sqlite3_column_double(stmt, 7)
                )
            )
        }
        return result
    }

    public func saveDownloads(_ downloads: [DownloadItem]) async throws {
        try executeTransaction {
            let deleteStmt = try prepare("delete from download_items;")
            defer { sqlite3_finalize(deleteStmt) }
            try stepDone(deleteStmt)

            let insertSQL = """
            insert into download_items (id, tab_id, filename, source_url, local_relative_path, size_bytes, status, progress)
            values (?, ?, ?, ?, ?, ?, ?, ?);
            """
            for d in downloads {
                let stmt = try prepare(insertSQL)
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_text(stmt, 1, d.id.uuidString, -1, sqliteTransient)
                if let tabID = d.tabID?.uuidString {
                    sqlite3_bind_text(stmt, 2, tabID, -1, sqliteTransient)
                } else {
                    sqlite3_bind_null(stmt, 2)
                }
                sqlite3_bind_text(stmt, 3, d.filename, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 4, d.sourceURL.absoluteString, -1, sqliteTransient)
                sqlite3_bind_text(stmt, 5, d.localRelativePath, -1, sqliteTransient)
                sqlite3_bind_int64(stmt, 6, d.sizeBytes)
                sqlite3_bind_text(stmt, 7, d.status.rawValue, -1, sqliteTransient)
                sqlite3_bind_double(stmt, 8, d.progress)
                try stepDone(stmt)
            }
        }
    }

    // MARK: - Entitlement Cache & Maintenance

    public func upsertEntitlementCache(productID: String, entitlement: EntitlementState, priceCents: Int, currency: String, transactionID: String?) throws {
        let sql = """
        insert into entitlement_cache (id, product_id, tier, status, price_cents, currency, latest_transaction_id, expires_at, last_verified_at, updated_at)
        values (?, ?, ?, ?, ?, ?, ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'), strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
        on conflict(product_id) do update set
          tier = excluded.tier,
          status = excluded.status,
          latest_transaction_id = excluded.latest_transaction_id,
          expires_at = excluded.expires_at,
          last_verified_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
          updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now');
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, UUID().uuidString, -1, sqliteTransient)
        sqlite3_bind_text(stmt, 2, productID, -1, sqliteTransient)
        sqlite3_bind_text(stmt, 3, entitlement.tier.rawValue, -1, sqliteTransient)
        sqlite3_bind_text(stmt, 4, entitlement.status.rawValue, -1, sqliteTransient)
        sqlite3_bind_int(stmt, 5, Int32(priceCents))
        sqlite3_bind_text(stmt, 6, currency, -1, sqliteTransient)
        if let transactionID {
            sqlite3_bind_text(stmt, 7, transactionID, -1, sqliteTransient)
        } else {
            sqlite3_bind_null(stmt, 7)
        }
        if let exp = entitlement.expiresAt {
            sqlite3_bind_text(stmt, 8, ISO8601DateFormatter().string(from: exp), -1, sqliteTransient)
        } else {
            sqlite3_bind_null(stmt, 8)
        }
        try stepDone(stmt)
    }

    public func markInterruptedDownloadsFailed() throws {
        let stmt = try prepare("update download_items set status = 'failed' where status = 'downloading';")
        defer { sqlite3_finalize(stmt) }
        try stepDone(stmt)
    }

    public func hasCompletedOnboarding() async -> Bool {
        defaults.bool(forKey: onboardingDefaultsKey)
    }

    public func setCompletedOnboarding(_ completed: Bool) async {
        defaults.set(completed, forKey: onboardingDefaultsKey)
    }

    // MARK: - SQLite Helpers

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            let msg = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown prepare error"
            throw SQLiteRepositoryError.prepareStatement(msg)
        }
        return stmt
    }

    private func stepDone(_ stmt: OpaquePointer?) throws {
        let rc = sqlite3_step(stmt)
        if rc != SQLITE_DONE {
            let msg = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "SQLite step error (\(rc))"
            throw SQLiteRepositoryError.executeStatement(msg)
        }
    }

    private func executeTransaction(_ work: () throws -> Void) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, "begin immediate transaction;", nil, nil, &errMsg) != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? "Begin transaction error"
            sqlite3_free(errMsg)
            throw SQLiteRepositoryError.executeStatement(msg)
        }
        do {
            try work()
            if sqlite3_exec(db, "commit;", nil, nil, &errMsg) != SQLITE_OK {
                let msg = errMsg.map { String(cString: $0) } ?? "Commit error"
                sqlite3_free(errMsg)
                throw SQLiteRepositoryError.executeStatement(msg)
            }
        } catch {
            sqlite3_exec(db, "rollback;", nil, nil, nil)
            throw error
        }
    }

    private func colText(_ stmt: OpaquePointer?, _ index: Int32) -> String {
        guard let ptr = sqlite3_column_text(stmt, index) else { return "" }
        return String(cString: ptr)
    }

    private func colOptionalText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
              let ptr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: ptr)
    }
}
