import CoreGraphics
import Foundation

// MARK: - Hardware & Display Status

public enum ExternalDisplayState: Equatable, Sendable {
    case disconnected
    case connected(displayName: String, resolution: CGSize, refreshRate: Int)

    public var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    public var resolution: CGSize {
        switch self {
        case .disconnected: CGSize(width: 1920, height: 1080)
        case .connected(_, let resolution, _): resolution
        }
    }
}

public enum HardwareVideoSupport: Equatable, Sendable {
    case supported(reason: String)
    case wirelessOnly(reason: String)
    case unsupported(reason: String)
}

public enum PermissionAccessState: String, Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

public enum PreferredInputMode: String, Codable, CaseIterable, Sendable {
    case physicalMouse
    case iphoneTrackpad
}

public enum SearchEngineOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case duckDuckGo = "DuckDuckGo"
    case google = "Google"
    case startpage = "Startpage"
    case bing = "Bing"

    public var id: String { rawValue }

    public func searchURL(for query: String) -> URL? {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        switch self {
        case .duckDuckGo: return URL(string: "https://duckduckgo.com/?q=\(encoded)")
        case .google: return URL(string: "https://www.google.com/search?q=\(encoded)")
        case .startpage: return URL(string: "https://www.startpage.com/sp/search?query=\(encoded)")
        case .bing: return URL(string: "https://www.bing.com/search?q=\(encoded)")
        }
    }
}

// MARK: - Display & Peripheral Entities (aligned with schema.sql)

public enum DisplayOrientation: String, Codable, CaseIterable, Sendable {
    case landscape
    case portrait
}

public enum ExternalDisplayOutputMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case extendDesktop = "extend"
    case mirrorDevice = "mirror"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .extendDesktop: "Extender monitor"
        case .mirrorDevice: "Duplicar imagen"
        }
    }
}

public enum DesktopWallpaper: String, Codable, CaseIterable, Identifiable, Sendable {
    case slateHorizon = "slate_horizon"
    case obsidianMesh = "obsidian_mesh"
    case arcticDusk = "arctic_dusk"
    case copperNight = "copper_night"
    case emeraldAurora = "emerald_aurora"
    case oledBlack = "oled_black"
    case customPhoto = "custom_photo"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .slateHorizon: "Horizonte Pizarra"
        case .obsidianMesh: "Malla Obsidiana"
        case .arcticDusk: "Crepúsculo Ártico"
        case .copperNight: "Cobre Nocturno"
        case .emeraldAurora: "Aurora Esmeralda"
        case .oledBlack: "Negro Puro OLED"
        case .customPhoto: "Foto personalizada"
        }
    }
}

public struct DisplayProfile: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var screenIdentifier: String
    public var displayName: String
    public var scaleFactor: Double
    public var overscanInset: Double
    public var targetFPS: Int
    public var orientation: DisplayOrientation
    public var wallpaper: DesktopWallpaper
    public var statusBarVisible: Bool
    public var showDesktopWidgets: Bool

    public init(
        id: UUID = UUID(),
        screenIdentifier: String = "primary-external",
        displayName: String = "Monitor Externo",
        scaleFactor: Double = 1.0,
        overscanInset: Double = 0.0,
        targetFPS: Int = 60,
        orientation: DisplayOrientation = .landscape,
        wallpaper: DesktopWallpaper = .slateHorizon,
        statusBarVisible: Bool = true,
        showDesktopWidgets: Bool = true
    ) {
        self.id = id
        self.screenIdentifier = screenIdentifier
        self.displayName = displayName
        self.scaleFactor = scaleFactor
        self.overscanInset = overscanInset
        self.targetFPS = targetFPS
        self.orientation = orientation
        self.wallpaper = wallpaper
        self.statusBarVisible = statusBarVisible
        self.showDesktopWidgets = showDesktopWidgets
    }
}

public enum CursorStyleOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case classicArrow = "classic_arrow"
    case minimalDot = "minimal_dot"
    case highContrast = "high_contrast"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .classicArrow: "Flecha clásica"
        case .minimalDot: "Punto minimalista"
        case .highContrast: "Alto contraste"
        }
    }
}

public struct PeripheralConfig: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var trackpadSensitivity: Double
    public var naturalScrolling: Bool
    public var tapToClick: Bool
    public var oledDarkTrackpad: Bool
    public var cursorSize: Double
    public var cursorStyle: CursorStyleOption
    public var adBlockEnabled: Bool
    public var micEnabled: Bool
    public var cameraEnabled: Bool
    public var searchEngine: SearchEngineOption
    public var homepageURL: String
    public var blockedDomains: [String]
    public var iCloudSyncEnabled: Bool
    public var gameControllerEnabled: Bool
    public var preferredInputMode: PreferredInputMode
    public var imeBarEnabled: Bool

    public init(
        id: UUID = UUID(),
        trackpadSensitivity: Double = 1.6,
        naturalScrolling: Bool = true,
        tapToClick: Bool = true,
        oledDarkTrackpad: Bool = true,
        cursorSize: Double = 1.0,
        cursorStyle: CursorStyleOption = .classicArrow,
        adBlockEnabled: Bool = true,
        micEnabled: Bool = false,
        cameraEnabled: Bool = false,
        searchEngine: SearchEngineOption = .duckDuckGo,
        homepageURL: String = "https://duckduckgo.com",
        blockedDomains: [String] = [],
        iCloudSyncEnabled: Bool = true,
        gameControllerEnabled: Bool = true,
        preferredInputMode: PreferredInputMode = .iphoneTrackpad,
        imeBarEnabled: Bool = false
    ) {
        self.id = id
        self.trackpadSensitivity = trackpadSensitivity
        self.naturalScrolling = naturalScrolling
        self.tapToClick = tapToClick
        self.oledDarkTrackpad = oledDarkTrackpad
        self.cursorSize = cursorSize
        self.cursorStyle = cursorStyle
        self.adBlockEnabled = adBlockEnabled
        self.micEnabled = micEnabled
        self.cameraEnabled = cameraEnabled
        self.searchEngine = searchEngine
        self.homepageURL = homepageURL
        self.blockedDomains = blockedDomains
        self.iCloudSyncEnabled = iCloudSyncEnabled
        self.gameControllerEnabled = gameControllerEnabled
        self.preferredInputMode = preferredInputMode
        self.imeBarEnabled = imeBarEnabled
    }
}

// MARK: - Virtual Desktops, Windows & Apps

public struct WorkspaceDesktop: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var name: String
    public var sortOrder: Int

    public init(id: UUID = UUID(), name: String, sortOrder: Int) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
    }
}

public enum WindowKind: String, Codable, Sendable {
    case browser
    case files
    case webApp = "web_app"
    case pdfViewer = "pdf_viewer"
    case officeViewer = "office_viewer"
    case notes
    case calculator
    case calendar
    case photos
    case mediaPlayer = "media_player"
    case desktopSettings = "desktop_settings"
    case appDrawer = "app_drawer"
    case utility
}

public struct DesktopWindow: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var desktopID: UUID
    public var kind: WindowKind
    public var title: String
    public var frame: CGRect
    public var restoreFrame: CGRect?
    public var zIndex: Int
    public var isMinimized: Bool
    public var isMaximized: Bool
    public var activeTabID: UUID?
    public var fileURL: URL?

    public init(
        id: UUID = UUID(),
        desktopID: UUID = DesktopWindow.defaultDesktopID,
        kind: WindowKind = .browser,
        title: String,
        frame: CGRect = CGRect(x: 80, y: 52, width: 980, height: 640),
        restoreFrame: CGRect? = nil,
        zIndex: Int = 0,
        isMinimized: Bool = false,
        isMaximized: Bool = false,
        activeTabID: UUID? = nil,
        fileURL: URL? = nil
    ) {
        self.id = id
        self.desktopID = desktopID
        self.kind = kind
        self.title = title
        self.frame = frame
        self.restoreFrame = restoreFrame
        self.zIndex = zIndex
        self.isMinimized = isMinimized
        self.isMaximized = isMaximized
        self.activeTabID = activeTabID
        self.fileURL = fileURL
    }

    public static let defaultDesktopID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
}

public struct BrowserTab: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var windowID: UUID
    public var tabIndex: Int
    public var url: URL
    public var title: String
    public var isDesktopMode: Bool
    public var zoomScale: Double
    public var isReadingMode: Bool
    public var canGoBack: Bool
    public var canGoForward: Bool
    public var isLoading: Bool
    public var progress: Double
    public var lastVisitedAt: Date

    public init(
        id: UUID = UUID(),
        windowID: UUID,
        tabIndex: Int,
        url: URL,
        title: String = "Nueva pestaña",
        isDesktopMode: Bool = true,
        zoomScale: Double = 1.0,
        isReadingMode: Bool = false,
        canGoBack: Bool = false,
        canGoForward: Bool = false,
        isLoading: Bool = false,
        progress: Double = 0.0,
        lastVisitedAt: Date = Date()
    ) {
        self.id = id
        self.windowID = windowID
        self.tabIndex = tabIndex
        self.url = url
        self.title = title
        self.isDesktopMode = isDesktopMode
        self.zoomScale = zoomScale
        self.isReadingMode = isReadingMode
        self.canGoBack = canGoBack
        self.canGoForward = canGoForward
        self.isLoading = isLoading
        self.progress = progress
        self.lastVisitedAt = lastVisitedAt
    }
}

public struct Bookmark: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var title: String
    public var url: URL
    public var symbolName: String
    public var showInBookmarksBar: Bool
    public var pinnedToDock: Bool
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        title: String,
        url: URL,
        symbolName: String = "globe",
        showInBookmarksBar: Bool = true,
        pinnedToDock: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.symbolName = symbolName
        self.showInBookmarksBar = showInBookmarksBar
        self.pinnedToDock = pinnedToDock
        self.sortOrder = sortOrder
    }
}

public enum DownloadStatus: String, Codable, Sendable {
    case downloading
    case completed
    case failed
    case cancelled
}

public struct DownloadItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var tabID: UUID?
    public var filename: String
    public var sourceURL: URL
    public var localRelativePath: String
    public var sizeBytes: Int64
    public var status: DownloadStatus
    public var progress: Double
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        tabID: UUID? = nil,
        filename: String,
        sourceURL: URL,
        localRelativePath: String,
        sizeBytes: Int64 = 0,
        status: DownloadStatus = .downloading,
        progress: Double = 0.0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.tabID = tabID
        self.filename = filename
        self.sourceURL = sourceURL
        self.localRelativePath = localRelativePath
        self.sizeBytes = sizeBytes
        self.status = status
        self.progress = progress
        self.createdAt = createdAt
    }
}

// MARK: - Productivity & Utility Entities

public struct DesktopNote: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var title: String
    public var body: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), title: String, body: String, updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }
}

public struct SavedCredential: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var host: String
    public var username: String
    public var password: String

    public init(id: UUID = UUID(), host: String, username: String, password: String) {
        self.id = id
        self.host = host
        self.username = username
        self.password = password
    }
}

public struct CalendarEventSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let calendarTitle: String

    public init(id: String, title: String, startDate: Date, endDate: Date, calendarTitle: String) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.calendarTitle = calendarTitle
    }
}

public struct ReminderItemSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let dueDate: Date?
    public let isCompleted: Bool

    public init(id: String, title: String, dueDate: Date?, isCompleted: Bool) {
        self.id = id
        self.title = title
        self.dueDate = dueDate
        self.isCompleted = isCompleted
    }
}

public enum SmartSearchCategory: String, CaseIterable, Identifiable, Sendable {
    case all = "Todo"
    case apps = "Apps"
    case files = "Archivos"
    case calculator = "Calculadora"
    case conversions = "Conversiones"
    case events = "Eventos"
    case web = "Web"

    public var id: String { rawValue }
}

// MARK: - Feature Flags & Monetization Entities

public enum FeatureFlags {
    /// Desbloquea todas las funciones Pro temporalmente hasta reactivar el paywall comercial.
    public static let unlockAllProTemporarily = true
}

public enum SubscriptionTier: String, Codable, CaseIterable, Identifiable, Sendable {
    case freeTrial = "free_trial"
    case weekly
    case yearly
    case lifetime
    case none

    public var id: String { rawValue }
}

public enum EntitlementStatus: String, Codable, Sendable {
    case active
    case expired
    case revoked
    case billingRetry = "billing_retry"
}

public struct PlanProduct: Identifiable, Equatable, Sendable {
    public let id: String
    public let tier: SubscriptionTier
    public let title: String
    public let subtitle: String
    public let formattedPrice: String
    public let priceCents: Int
    public let currency: String
    public let badgeText: String?

    public init(
        id: String,
        tier: SubscriptionTier,
        title: String,
        subtitle: String,
        formattedPrice: String,
        priceCents: Int,
        currency: String = "EUR",
        badgeText: String? = nil
    ) {
        self.id = id
        self.tier = tier
        self.title = title
        self.subtitle = subtitle
        self.formattedPrice = formattedPrice
        self.priceCents = priceCents
        self.currency = currency
        self.badgeText = badgeText
    }
}

public struct EntitlementState: Equatable, Sendable {
    public var tier: SubscriptionTier
    public var status: EntitlementStatus
    public var expiresAt: Date?
    public var lastVerifiedAt: Date

    public var isUnlocked: Bool {
        if FeatureFlags.unlockAllProTemporarily {
            return true
        }
        return status == .active && tier != .none
    }

    public init(
        tier: SubscriptionTier = .freeTrial,
        status: EntitlementStatus = .active,
        expiresAt: Date? = Calendar.current.date(byAdding: .day, value: 7, to: Date()),
        lastVerifiedAt: Date = Date()
    ) {
        self.tier = tier
        self.status = status
        self.expiresAt = expiresAt
        self.lastVerifiedAt = lastVerifiedAt
    }
}

// MARK: - Navigation & Input Routing

public enum CompanionSheetRoute: Identifiable, Equatable, Sendable {
    case onboarding
    case trackpadMode
    case paywall
    case mobileFallback(tabID: UUID)
    case secondaryMonitorMode

    public var id: String {
        switch self {
        case .onboarding: "onboarding"
        case .trackpadMode: "trackpad"
        case .paywall: "paywall"
        case .mobileFallback(let tabID): "fallback-\(tabID.uuidString)"
        case .secondaryMonitorMode: "secondary-monitor"
        }
    }
}

public enum PointerButton: Sendable {
    case left
    case right
}
