import CoreGraphics
import Foundation
import Observation

public enum DesktopError: LocalizedError, Equatable {
    case invalidURL
    case windowNotFound
    case purchaseFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL: "La dirección web introducida no es válida."
        case .windowNotFound: "No se encontró la ventana solicitada."
        case .purchaseFailed(let message): message
        }
    }
}

/// Coordinador central `@MainActor` compartido entre la ventana del iPhone y la escena externa.
@Observable
@MainActor
public final class DesktopCoordinator {
    // Hardware & connection state
    public private(set) var externalDisplay: ExternalDisplayState = .disconnected
    public var isSimulatedDisplayActive = false
    public var displayOutputMode: ExternalDisplayOutputMode = .extendDesktop {
        didSet {
            UserDefaults.standard.set(displayOutputMode.rawValue, forKey: "com.spanpane.outputMode")
            onRefreshDisplaysRequested?()
        }
    }
    public private(set) var hardwareSupport: HardwareVideoSupport = .supported(reason: "")
    public private(set) var displayDiagnosticsDetail = "Sin escaneo de pantallas aún"
    public var customWallpaperData: Data?
    public var wallpaperDimming: Double = 0.25 {
        didSet {
            UserDefaults.standard.set(wallpaperDimming, forKey: "com.spanpane.wallpaperDimming")
        }
    }
    public var onRefreshDisplaysRequested: (@MainActor () -> Void)?
    public var isPhysicalKeyboardConnected = false
    public var isPhysicalMouseConnected = false
    public var isGameControllerConnected = false
    public var audioOutputLabel = "Altavoz"

    // Permissions
    public private(set) var micPermission: PermissionAccessState = .notDetermined
    public private(set) var cameraPermission: PermissionAccessState = .notDetermined

    // Persisted domain state
    public var displayProfile = DisplayProfile()
    public var peripheralConfig = PeripheralConfig()
    public private(set) var desktops: [WorkspaceDesktop] = [
        WorkspaceDesktop(id: DesktopWindow.defaultDesktopID, name: "Escritorio 1", sortOrder: 0)
    ]
    public var activeDesktopID: UUID = DesktopWindow.defaultDesktopID
    public private(set) var windows: [DesktopWindow] = []
    public private(set) var tabs: [BrowserTab] = []
    public private(set) var bookmarks: [Bookmark] = []
    public private(set) var downloads: [DownloadItem] = []
    public private(set) var notes: [DesktopNote] = [
        DesktopNote(title: "Notas rápidas", body: "Lista de tareas del escritorio externo:\n- Revisar documento Q3\n- Probar reunión en pantalla grande")
    ]
    public private(set) var savedCredentials: [SavedCredential] = []
    public private(set) var calendarEvents: [CalendarEventSummary] = []
    public private(set) var reminders: [ReminderItemSummary] = []
    public private(set) var entitlement = EntitlementState()
    public private(set) var availablePlans: [PlanProduct] = []

    // Active UI state
    public var activeWindowID: UUID?
    public let cursorState = CursorState()
    public let hitRegistry = DesktopHitRegistry()
    public var webContentFrames: [UUID: CGRect] = [:]
    public var isPointerLockRequested = false {
        didSet {
            guard isPointerLockRequested != oldValue else { return }
            onPointerLockPreferenceChanged?()
        }
    }
    public var isPointerLockedBySystem = false
    public var userDisabledPointerLock = false
    public var mouseMoveEventCount = 0
    public var mouseButtonEventCount = 0
    public var lastClickDiagnostic: String?
    public var isCursorVisible: Bool {
        get { cursorState.isVisible }
        set { cursorState.isVisible = newValue }
    }
    public var cursorPosition: CGPoint {
        get { cursorState.position }
        set { cursorState.position = newValue }
    }
    public var isCinemaMode = false
    public var activeSheet: CompanionSheetRoute?
    public var mobileFallbackTabID: UUID?
    public var isSmartSearchVisible = false
    public var lastErrorMessage: String?

    // Pending synthetic events for live WKWebView bridges
    public private(set) var pendingClickToken: (id: UUID, point: CGPoint, button: PointerButton)?
    public private(set) var pendingScrollToken: (id: UUID, point: CGPoint, delta: CGVector)?
    public private(set) var pendingTextInputToken: (id: UUID, text: String)?
    public var onPointerLockPreferenceChanged: (@MainActor () -> Void)?

    private let repository: any LocalRepositoryProtocol
    private let capabilityService: any DisplayCapabilityServiceProtocol
    private let permissionsService: any PermissionsServiceProtocol
    private let billingService: any BillingServiceProtocol
    private let eventKitService = EventKitService()
    private let keychainVault = KeychainVaultService()
    private let iCloudSync = ICloudSyncService()

    public var effectiveExternalState: ExternalDisplayState {
        let baseState: ExternalDisplayState
        if case .connected = externalDisplay {
            baseState = externalDisplay
        } else if isSimulatedDisplayActive {
            baseState = .connected(displayName: "Vista Previa Simulada", resolution: CGSize(width: 1280, height: 720), refreshRate: 60)
        } else {
            return .disconnected
        }

        if case .connected(let name, let res, let fps) = baseState,
           displayProfile.orientation == .portrait,
           res.width > res.height {
            return .connected(displayName: name, resolution: CGSize(width: res.height, height: res.width), refreshRate: fps)
        }
        return baseState
    }

    public var visibleDesktopWindows: [DesktopWindow] {
        windows
            .filter { $0.desktopID == activeDesktopID && !$0.isMinimized }
            .sorted { $0.zIndex < $1.zIndex }
    }

    public init(
        repository: any LocalRepositoryProtocol,
        capabilityService: any DisplayCapabilityServiceProtocol,
        permissionsService: any PermissionsServiceProtocol,
        billingService: any BillingServiceProtocol
    ) {
        self.repository = repository
        self.capabilityService = capabilityService
        self.permissionsService = permissionsService
        self.billingService = billingService
    }

    // MARK: - Bootstrap

    public func bootstrap() async {
        if let savedMode = UserDefaults.standard.string(forKey: "com.spanpane.outputMode"),
           let mode = ExternalDisplayOutputMode(rawValue: savedMode) {
            displayOutputMode = mode
        }
        if UserDefaults.standard.object(forKey: "com.spanpane.wallpaperDimming") != nil {
            wallpaperDimming = UserDefaults.standard.double(forKey: "com.spanpane.wallpaperDimming")
        }
        loadCustomWallpaperFromDisk()

        hardwareSupport = capabilityService.evaluateHardwareSupport()
        micPermission = permissionsService.permissionState(for: .microphone)
        cameraPermission = permissionsService.permissionState(for: .camera)
        savedCredentials = await keychainVault.loadCredentials()

        do {
            async let profile = repository.loadDisplayProfile(screenIdentifier: "primary-external")
            async let peripheral = repository.loadPeripheralConfig()
            async let loadedWindows = repository.loadWindows()
            async let loadedTabs = repository.loadTabs()
            async let loadedBookmarks = repository.loadBookmarks()
            async let loadedDownloads = repository.loadDownloads()
            async let loadedPlans = billingService.loadAvailablePlans()
            async let loadedEntitlement = billingService.currentEntitlement()
            async let onboardingDone = repository.hasCompletedOnboarding()

            let loadedProfile = try await profile
            if !externalDisplay.isConnected {
                self.displayProfile = loadedProfile
            } else {
                var merged = loadedProfile
                merged.screenIdentifier = self.displayProfile.screenIdentifier
                merged.displayName = self.displayProfile.displayName
                self.displayProfile = merged
            }
            self.peripheralConfig = try await peripheral
            self.windows = try await loadedWindows
            self.tabs = try await loadedTabs
            self.bookmarks = try await loadedBookmarks
            self.downloads = try await loadedDownloads
            self.availablePlans = try await loadedPlans
            self.entitlement = try await loadedEntitlement
            self.activeWindowID = visibleDesktopWindows.last?.id

            if self.peripheralConfig.iCloudSyncEnabled {
                let pulled = iCloudSync.pullIfAvailable()
                if let syncedBookmarks = pulled.bookmarks, !syncedBookmarks.isEmpty, self.bookmarks.count <= 5 {
                    self.bookmarks = syncedBookmarks
                }
            }

            if await !onboardingDone {
                activeSheet = .onboarding
            }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func completeOnboarding() async {
        await repository.setCompletedOnboarding(true)
        if activeSheet == .onboarding {
            activeSheet = nil
        }
    }

    // MARK: - Virtual Desktops

    public func addDesktop() {
        let nextOrder = desktops.count
        let newDesktop = WorkspaceDesktop(name: "Escritorio \(nextOrder + 1)", sortOrder: nextOrder)
        desktops.append(newDesktop)
        activeDesktopID = newDesktop.id
        activeWindowID = nil
    }

    public func switchDesktop(_ id: UUID) {
        guard desktops.contains(where: { $0.id == id }) else { return }
        activeDesktopID = id
        activeWindowID = visibleDesktopWindows.last?.id
    }

    // MARK: - F01 External Display Lifecycle

    public func attachExternalDisplay(identifier: String, name: String, resolution: CGSize, refreshRate: Int) async {
        markExternalDisplayConnected(
            identifier: identifier,
            name: name,
            resolution: resolution,
            refreshRate: refreshRate
        )
        try? await repository.saveDisplayProfile(displayProfile)
    }

    public func markExternalDisplayConnected(identifier: String, name: String, resolution: CGSize, refreshRate: Int) {
        let previousResolution = effectiveExternalState.resolution
        let wasConnected = externalDisplay.isConnected
        externalDisplay = .connected(displayName: name, resolution: resolution, refreshRate: refreshRate)
        displayProfile.screenIdentifier = identifier
        displayProfile.displayName = name
        let effectiveRes = effectiveExternalState.resolution
        if !wasConnected || previousResolution != effectiveRes {
            cursorPosition = CGPoint(x: effectiveRes.width / 2, y: effectiveRes.height / 2)
        }
    }

    public func detachExternalDisplay() async {
        externalDisplay = .disconnected
        try? await repository.saveWindows(windows)
        try? await repository.saveTabs(tabs)
    }

    public func updateDisplayDiagnostics(_ detail: String) {
        guard displayDiagnosticsDetail != detail else { return }
        displayDiagnosticsDetail = detail
    }

    public func refreshExternalDisplayDetection() {
        onRefreshDisplaysRequested?()
    }

    public func setCustomWallpaper(imageData: Data) {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Wallpaper", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let target = dir.appendingPathComponent("custom_wallpaper.jpg")
        try? imageData.write(to: target, options: .atomic)
        customWallpaperData = imageData
        displayProfile.wallpaper = .customPhoto
        saveSettings()
    }

    private func loadCustomWallpaperFromDisk() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        if let target = docs?.appendingPathComponent("Wallpaper/custom_wallpaper.jpg"),
           let data = try? Data(contentsOf: target) {
            customWallpaperData = data
        }
    }

    // MARK: - F05 Window Management & Built-in App Launcher

    public func openBrowserWindow(initialURL: URL? = nil, title: String = "Navegador Escritorio") {
        let nextZ = (windows.map(\.zIndex).max() ?? 0) + 1
        let offset = CGFloat((windows.count % 5) * 28)
        let canvasSize = effectiveExternalState.resolution
        let defaultWidth = min(980.0, max(360.0, canvasSize.width - 140.0))
        let defaultHeight = min(640.0, max(280.0, canvasSize.height - 140.0))

        let windowID = UUID()
        let tabID = UUID()
        let targetURL = initialURL ?? URL(string: peripheralConfig.homepageURL) ?? URL(string: "https://duckduckgo.com")!

        let newTab = BrowserTab(
            id: tabID,
            windowID: windowID,
            tabIndex: 0,
            url: targetURL,
            title: title
        )
        let newWindow = DesktopWindow(
            id: windowID,
            desktopID: activeDesktopID,
            kind: .browser,
            title: title,
            frame: clampFrame(CGRect(x: 64 + offset, y: 48 + offset, width: defaultWidth, height: defaultHeight)),
            zIndex: nextZ,
            activeTabID: tabID
        )

        tabs.append(newTab)
        windows.append(newWindow)
        activeWindowID = windowID
        persistLayoutAsync()
    }

    public func openBuiltInApp(_ kind: WindowKind, title: String? = nil, fileURL: URL? = nil) {
        if fileURL == nil,
           let existing = windows.first(where: { $0.desktopID == activeDesktopID && $0.kind == kind }) {
            focusWindow(existing.id)
            return
        }

        let nextZ = (windows.map(\.zIndex).max() ?? 0) + 1
        let offset = CGFloat((windows.count % 5) * 26)
        let size: CGSize
        switch kind {
        case .calculator: size = CGSize(width: 320, height: 440)
        case .appDrawer: size = CGSize(width: 680, height: 520)
        case .notes: size = CGSize(width: 640, height: 480)
        default: size = CGSize(width: 820, height: 560)
        }

        let resolvedTitle = title ?? defaultTitle(for: kind)
        let window = DesktopWindow(
            desktopID: activeDesktopID,
            kind: kind,
            title: resolvedTitle,
            frame: clampFrame(CGRect(x: 110 + offset, y: 64 + offset, width: size.width, height: size.height)),
            zIndex: nextZ,
            fileURL: fileURL
        )
        windows.append(window)
        activeWindowID = window.id
        persistLayoutAsync()
    }

    private func defaultTitle(for kind: WindowKind) -> String {
        switch kind {
        case .browser: "Navegador Escritorio"
        case .files: "Archivos"
        case .webApp: "Aplicación Web"
        case .pdfViewer: "Visor PDF"
        case .officeViewer: "Visor Office"
        case .notes: "Notas"
        case .calculator: "Calculadora"
        case .calendar: "Calendario y Recordatorios"
        case .photos: "Fototeca"
        case .mediaPlayer: "Reproductor Multimedia"
        case .desktopSettings: "Ajustes de Escritorio"
        case .appDrawer: "Aplicaciones"
        case .utility: "Utilidad"
        }
    }

    public func focusWindow(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        let maxZ = windows.map(\.zIndex).max() ?? 0
        windows[index].zIndex = maxZ + 1
        windows[index].isMinimized = false
        activeDesktopID = windows[index].desktopID
        activeWindowID = id
    }

    public func updateWindowFrame(_ id: UUID, newFrame: CGRect) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        windows[index].frame = clampFrame(newFrame)
        windows[index].isMaximized = false
    }

    public func minimizeWindow(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        windows[index].isMinimized = true
        if activeWindowID == id {
            activeWindowID = visibleDesktopWindows.last?.id
        }
        persistLayoutAsync()
    }

    public func toggleMaximizeWindow(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        if windows[index].isMaximized && !isCinemaMode {
            if let restore = windows[index].restoreFrame {
                windows[index].frame = clampFrame(restore)
            }
            windows[index].isMaximized = false
        } else {
            if !windows[index].isMaximized {
                windows[index].restoreFrame = windows[index].frame
            }
            let size = effectiveExternalState.resolution
            let topInset = isCinemaMode ? 0.0 : (displayProfile.statusBarVisible ? 32.0 : 8.0)
            let bottomDockInset = isCinemaMode ? 0.0 : 76.0
            let horizontalInset = isCinemaMode ? 0.0 : 8.0
            windows[index].frame = CGRect(
                x: horizontalInset,
                y: topInset,
                width: max(320, size.width - horizontalInset * 2),
                height: max(240, size.height - topInset - bottomDockInset)
            )
            windows[index].isMaximized = true
        }
        focusWindow(id)
        persistLayoutAsync()
    }

    public func closeWindow(_ id: UUID) {
        windows.removeAll { $0.id == id }
        tabs.removeAll { $0.windowID == id }
        if activeWindowID == id {
            activeWindowID = visibleDesktopWindows.last?.id
        }
        persistLayoutAsync()
    }

    public func clampFrame(_ frame: CGRect) -> CGRect {
        let bounds = effectiveExternalState.resolution
        if isCinemaMode {
            return CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height)
        }
        let minW: CGFloat = 280
        let minH: CGFloat = 220
        let clampedW = min(max(frame.width, minW), max(minW, bounds.width - 16))
        let clampedH = min(max(frame.height, minH), max(minH, bounds.height - 90))
        let clampedX = min(max(frame.minX, 0), max(0, bounds.width - clampedW))
        let clampedY = min(max(frame.minY, 28), max(28, bounds.height - clampedH - 68))
        return CGRect(x: clampedX, y: clampedY, width: clampedW, height: clampedH)
    }

    // MARK: - F02 Multi-Tab, Context Menu & Navigation

    public func tabs(for windowID: UUID) -> [BrowserTab] {
        tabs.filter { $0.windowID == windowID }.sorted { $0.tabIndex < $1.tabIndex }
    }

    public func openTab(in windowID: UUID, url: URL? = nil) {
        guard let wIndex = windows.firstIndex(where: { $0.id == windowID }) else { return }
        let existing = tabs(for: windowID)
        let nextIndex = (existing.map(\.tabIndex).max() ?? -1) + 1
        let tab = BrowserTab(
            windowID: windowID,
            tabIndex: nextIndex,
            url: url ?? URL(string: peripheralConfig.homepageURL) ?? URL(string: "https://duckduckgo.com")!,
            title: "Nueva pestaña"
        )
        tabs.append(tab)
        windows[wIndex].activeTabID = tab.id
        focusWindow(windowID)
        persistLayoutAsync()
    }

    public func selectTab(_ tabID: UUID, in windowID: UUID) {
        guard let wIndex = windows.firstIndex(where: { $0.id == windowID }) else { return }
        windows[wIndex].activeTabID = tabID
        focusWindow(windowID)
    }

    public func closeTab(_ tabID: UUID, in windowID: UUID) {
        tabs.removeAll { $0.id == tabID }
        let remaining = tabs(for: windowID)
        if remaining.isEmpty {
            closeWindow(windowID)
            return
        }
        for (idx, item) in remaining.enumerated() {
            if let tIdx = tabs.firstIndex(where: { $0.id == item.id }) {
                tabs[tIdx].tabIndex = idx
            }
        }
        if let wIndex = windows.firstIndex(where: { $0.id == windowID }),
           windows[wIndex].activeTabID == tabID {
            windows[wIndex].activeTabID = remaining.last?.id
        }
        persistLayoutAsync()
    }

    public func normalizeInputToURL(_ rawInput: String) -> URL? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let direct = URL(string: trimmed), let scheme = direct.scheme, ["http", "https"].contains(scheme.lowercased()) {
            return direct
        }
        if !trimmed.contains(" "), (trimmed.contains(".") || trimmed.contains(":")) {
            let isLocalHTTP = trimmed.hasPrefix("localhost")
                || trimmed.hasPrefix("192.168.")
                || trimmed.hasPrefix("10.")
                || trimmed.hasPrefix("172.")
                || trimmed.contains(".local")
                || trimmed.contains(":")
            return URL(string: "\(isLocalHTTP ? "http" : "https")://\(trimmed)")
        }
        return peripheralConfig.searchEngine.searchURL(for: trimmed)
    }

    public func normalizeAppURLOrScheme(_ rawInput: String) -> URL? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let direct = URL(string: trimmed), let scheme = direct.scheme, !scheme.isEmpty, trimmed.contains("://") {
            return direct
        }
        return normalizeInputToURL(trimmed)
    }

    public func navigateTab(_ tabID: UUID, rawInput: String) {
        guard let url = normalizeInputToURL(rawInput),
              let index = tabs.firstIndex(where: { $0.id == tabID }) else {
            lastErrorMessage = DesktopError.invalidURL.localizedDescription
            return
        }
        tabs[index].url = url
        tabs[index].lastVisitedAt = Date()
        persistLayoutAsync()
    }

    public func setTabZoom(tabID: UUID, scale: Double) {
        guard let index = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        let clamped = min(max(scale, 0.5), 2.0)
        tabs[index].zoomScale = clamped
        WebViewPool.shared.setZoom(tabID: tabID, scale: clamped)
    }

    public func toggleDesktopUserAgent(tabID: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        tabs[index].isDesktopMode.toggle()
        WebViewPool.shared.setDesktopUserAgent(tabID: tabID, desktop: tabs[index].isDesktopMode)
    }

    public func toggleReadingMode(tabID: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        tabs[index].isReadingMode.toggle()
        WebViewPool.shared.setReadingMode(tabID: tabID, enabled: tabs[index].isReadingMode)
    }

    public func toggleBlockAdsForHost(_ host: String) {
        if let idx = peripheralConfig.blockedDomains.firstIndex(of: host) {
            peripheralConfig.blockedDomains.remove(at: idx)
        } else {
            peripheralConfig.blockedDomains.append(host)
        }
        saveSettings()
    }

    public func addSiteToDock(title: String, url: URL, symbolName: String = "app.badge.fill", pinToDock: Bool = true) {
        if let idx = bookmarks.firstIndex(where: { $0.url == url }) {
            bookmarks[idx].title = String(title.prefix(24))
            bookmarks[idx].symbolName = symbolName
            bookmarks[idx].pinnedToDock = pinToDock
        } else {
            let order = (bookmarks.map(\.sortOrder).max() ?? -1) + 1
            bookmarks.append(
                Bookmark(
                    title: String(title.prefix(24)),
                    url: url,
                    symbolName: symbolName,
                    showInBookmarksBar: true,
                    pinnedToDock: pinToDock,
                    sortOrder: order
                )
            )
        }
        saveBookmarksAsync()
    }

    public func removeBookmark(id: UUID) {
        bookmarks.removeAll { $0.id == id }
        saveBookmarksAsync()
    }

    public func togglePinToDock(bookmarkID: UUID) {
        guard let idx = bookmarks.firstIndex(where: { $0.id == bookmarkID }) else { return }
        bookmarks[idx].pinnedToDock.toggle()
        saveBookmarksAsync()
    }

    public func toggleCinemaMode() {
        isCinemaMode.toggle()
        if let activeID = activeWindowID,
           let idx = windows.firstIndex(where: { $0.id == activeID }) {
            if isCinemaMode {
                if !windows[idx].isMaximized {
                    windows[idx].restoreFrame = windows[idx].frame
                }
                let size = effectiveExternalState.resolution
                windows[idx].frame = CGRect(x: 0, y: 0, width: size.width, height: size.height)
                windows[idx].isMaximized = true
            } else if windows[idx].isMaximized {
                if let restore = windows[idx].restoreFrame {
                    windows[idx].frame = clampFrame(restore)
                }
                windows[idx].isMaximized = false
            }
        }
    }

    public func updateTabMetadata(tabID: UUID, title: String?, url: URL?, canGoBack: Bool, canGoForward: Bool, isLoading: Bool, progress: Double) {
        guard let index = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        if let title, !title.isEmpty {
            tabs[index].title = title
        }
        if let url {
            tabs[index].url = url
        }
        tabs[index].canGoBack = canGoBack
        tabs[index].canGoForward = canGoForward
        tabs[index].isLoading = isLoading
        tabs[index].progress = progress
    }

    public func toggleBookmark(for tab: BrowserTab) {
        if let idx = bookmarks.firstIndex(where: { $0.url == tab.url }) {
            bookmarks.remove(at: idx)
        } else {
            let order = (bookmarks.map(\.sortOrder).max() ?? -1) + 1
            bookmarks.append(
                Bookmark(
                    title: String(tab.title.prefix(24)),
                    url: tab.url,
                    symbolName: "star.fill",
                    showInBookmarksBar: true,
                    pinnedToDock: false,
                    sortOrder: order
                )
            )
        }
        saveBookmarksAsync()
    }

    public func isBookmarked(_ url: URL) -> Bool {
        bookmarks.contains { $0.url == url }
    }

    // MARK: - Importers, Notes, Calendar & Smart Search

    public func importBookmarksHTML(_ html: String) -> Int {
        let imported = BrowserImporterService.parseNetscapeBookmarksHTML(html)
        guard !imported.isEmpty else { return 0 }
        let existingURLs = Set(bookmarks.map(\.url))
        let fresh = imported.filter { !existingURLs.contains($0.url) }
        bookmarks.append(contentsOf: fresh)
        saveBookmarksAsync()
        return fresh.count
    }

    public func importPasswordsCSV(_ csv: String) async -> Int {
        let imported = BrowserImporterService.parsePasswordsCSV(csv)
        guard !imported.isEmpty else { return 0 }
        savedCredentials.append(contentsOf: imported)
        await keychainVault.saveCredentials(savedCredentials)
        return imported.count
    }

    public func addNote(title: String = "Nueva nota", body: String = "") {
        notes.insert(DesktopNote(title: title, body: body), at: 0)
    }

    public func updateNote(_ note: DesktopNote) {
        if let idx = notes.firstIndex(where: { $0.id == note.id }) {
            var updated = note
            updated.updatedAt = Date()
            notes[idx] = updated
        }
    }

    public func deleteNote(_ id: UUID) {
        notes.removeAll { $0.id == id }
    }

    public func refreshCalendarAndReminders() async {
        let data = await eventKitService.requestCalendarAndReminders()
        calendarEvents = data.events
        reminders = data.reminders
    }

    public func toggleSmartSearch() {
        isSmartSearchVisible.toggle()
    }

    // MARK: - F03 & F04 Virtual Cursor & Input Routing

    public func moveCursor(by delta: CGVector) {
        let size = effectiveExternalState.resolution
        let factor = peripheralConfig.trackpadSensitivity
        let nextX = min(max(cursorState.position.x + delta.dx * factor, 0), max(1, size.width - 2))
        let nextY = min(max(cursorState.position.y + delta.dy * factor, 0), max(1, size.height - 2))
        cursorState.position = CGPoint(x: nextX, y: nextY)
        cursorState.isVisible = true
    }

    public func moveCursorAbsolute(to point: CGPoint) {
        let size = effectiveExternalState.resolution
        cursorState.position = CGPoint(
            x: min(max(point.x, 0), max(1, size.width - 2)),
            y: min(max(point.y, 0), max(1, size.height - 2))
        )
        cursorState.isVisible = true
    }

    public func dispatchClick(button: PointerButton = .left) {
        cursorState.isVisible = true
        cursorState.clickPulseID = UUID()
        let point = cursorState.position

        if button == .left, let hit = hitRegistry.hitTestWithID(point) {
            lastClickDiagnostic = "Clic (\(Int(point.x)),\(Int(point.y))) → \(hit.id)"
            hit.action()
            return
        }

        if let hitWindow = visibleDesktopWindows
            .filter({ $0.frame.contains(point) })
            .last {
            focusWindow(hitWindow.id)
            if hitWindow.kind == .browser,
               let tabID = hitWindow.activeTabID ?? tabs(for: hitWindow.id).first?.id {
                let fallbackWebFrame = CGRect(
                    x: hitWindow.frame.minX,
                    y: hitWindow.frame.minY + 134,
                    width: max(1, hitWindow.frame.width),
                    height: max(1, hitWindow.frame.height - 134)
                )
                let webFrame = hitRegistry.webFrame(for: hitWindow.id) ?? webContentFrames[hitWindow.id] ?? fallbackWebFrame
                let local = CGPoint(x: point.x - webFrame.minX, y: point.y - webFrame.minY)
                if local.x >= 0, local.y >= 0, local.x <= webFrame.width, local.y <= webFrame.height {
                    lastClickDiagnostic = "Clic (\(Int(point.x)),\(Int(point.y))) → Web (\(Int(local.x)),\(Int(local.y)))"
                    WebViewPool.shared.injectClick(tabID: tabID, localPoint: local, button: button)
                } else {
                    lastClickDiagnostic = "Clic (\(Int(point.x)),\(Int(point.y))) → Ventana \(hitWindow.title)"
                }
            } else {
                lastClickDiagnostic = "Clic (\(Int(point.x)),\(Int(point.y))) → \(hitWindow.title)"
            }
        } else {
            lastClickDiagnostic = "Clic (\(Int(point.x)),\(Int(point.y))) → Fondo"
        }
        pendingClickToken = (UUID(), point, button)
    }

    public func dispatchScroll(delta: CGVector) {
        let sign: CGFloat = peripheralConfig.naturalScrolling ? 1 : -1
        let adjusted = CGVector(dx: delta.dx * sign, dy: delta.dy * sign)
        let point = cursorState.position
        if let hitWindow = visibleDesktopWindows.filter({ $0.frame.contains(point) }).last ?? windows.first(where: { $0.id == activeWindowID }),
           hitWindow.kind == .browser,
           let tabID = hitWindow.activeTabID ?? tabs(for: hitWindow.id).first?.id {
            let webFrame = hitRegistry.webFrame(for: hitWindow.id) ?? webContentFrames[hitWindow.id] ?? hitWindow.frame
            let local = CGPoint(x: max(0, point.x - webFrame.minX), y: max(0, point.y - webFrame.minY))
            WebViewPool.shared.injectScroll(tabID: tabID, localPoint: local, delta: adjusted)
        }
        pendingScrollToken = (UUID(), point, adjusted)
    }

    public func sendVirtualText(_ text: String) {
        guard !text.isEmpty else { return }
        if let activeID = activeWindowID ?? visibleDesktopWindows.last(where: { $0.kind == .browser })?.id,
           let window = windows.first(where: { $0.id == activeID }),
           window.kind == .browser,
           let tabID = window.activeTabID ?? tabs(for: window.id).first?.id {
            WebViewPool.shared.injectText(tabID: tabID, text: text)
        }
        pendingTextInputToken = (UUID(), text)
    }

    // MARK: - F06 Mobile Fallback Reparenting

    public func openMobileFallbackForActiveTab() {
        if let activeID = activeWindowID,
           let window = windows.first(where: { $0.id == activeID }),
           let tabID = window.activeTabID {
            mobileFallbackTabID = tabID
            activeSheet = .mobileFallback(tabID: tabID)
        } else if let firstTab = tabs.first {
            mobileFallbackTabID = firstTab.id
            activeSheet = .mobileFallback(tabID: firstTab.id)
        }
    }

    public func returnFromMobileFallback() {
        mobileFallbackTabID = nil
        if case .mobileFallback = activeSheet {
            activeSheet = nil
        }
    }

    // MARK: - F07 & F08 Settings, Permissions & Monetization

    public func toggleMicrophone() async {
        if micPermission == .authorized {
            peripheralConfig.micEnabled.toggle()
        } else {
            micPermission = await permissionsService.requestPermission(for: .microphone)
            peripheralConfig.micEnabled = (micPermission == .authorized)
        }
        try? await repository.savePeripheralConfig(peripheralConfig)
    }

    public func toggleCamera() async {
        if cameraPermission == .authorized {
            peripheralConfig.cameraEnabled.toggle()
        } else {
            cameraPermission = await permissionsService.requestPermission(for: .camera)
            peripheralConfig.cameraEnabled = (cameraPermission == .authorized)
        }
        try? await repository.savePeripheralConfig(peripheralConfig)
    }

    public func toggleAdBlock() {
        peripheralConfig.adBlockEnabled.toggle()
        saveSettings()
    }

    public func saveSettings() {
        WebViewPool.shared.setAdBlockEnabled(
            peripheralConfig.adBlockEnabled,
            blockedDomains: peripheralConfig.blockedDomains
        )
        iCloudSync.push(bookmarks: bookmarks, config: peripheralConfig)
        Task {
            try? await repository.saveDisplayProfile(displayProfile)
            try? await repository.savePeripheralConfig(peripheralConfig)
        }
    }

    public func purchasePlan(productID: String) async throws {
        entitlement = try await billingService.purchase(productID: productID)
    }

    public func restorePurchases() async throws {
        entitlement = try await billingService.restorePurchases()
    }

    public func clearDownloads() {
        downloads.removeAll()
        Task { try? await repository.saveDownloads(downloads) }
    }

    public func upsertDownload(_ item: DownloadItem) {
        if let idx = downloads.firstIndex(where: { $0.id == item.id }) {
            downloads[idx] = item
        } else {
            downloads.insert(item, at: 0)
        }
        let snapshot = downloads
        Task { try? await repository.saveDownloads(snapshot) }
    }

    public func applyEntitlementUpdate(_ newState: EntitlementState) {
        entitlement = newState
    }

    private func saveBookmarksAsync() {
        let snapshot = bookmarks
        iCloudSync.push(bookmarks: snapshot, config: peripheralConfig)
        Task { try? await repository.saveBookmarks(snapshot) }
    }

    private func persistLayoutAsync() {
        let windowsSnapshot = windows
        let tabsSnapshot = tabs
        Task {
            try? await repository.saveWindows(windowsSnapshot)
            try? await repository.saveTabs(tabsSnapshot)
        }
    }
}
