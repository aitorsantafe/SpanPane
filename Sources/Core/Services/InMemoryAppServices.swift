import AVFoundation
import Foundation
import UIKit

// MARK: - In-Memory Seed Repository (replaced by GRDB SQLite in /replica-backend)

public actor InMemoryLocalRepository: LocalRepositoryProtocol {
    private var profiles: [String: DisplayProfile] = [:]
    private var peripheralConfig = PeripheralConfig()
    private var windows: [DesktopWindow]
    private var tabs: [BrowserTab]
    private var bookmarks: [Bookmark]
    private var downloads: [DownloadItem]
    private var onboardingDone = false

    public init() {
        let browserWindowID = UUID()
        let firstTabID = UUID()
        let secondTabID = UUID()

        self.tabs = [
            BrowserTab(
                id: firstTabID,
                windowID: browserWindowID,
                tabIndex: 0,
                url: URL(string: "https://duckduckgo.com")!,
                title: "Buscador Escritorio"
            ),
            BrowserTab(
                id: secondTabID,
                windowID: browserWindowID,
                tabIndex: 1,
                url: URL(string: "https://www.wikipedia.org")!,
                title: "Wikipedia"
            )
        ]

        self.windows = [
            DesktopWindow(
                id: browserWindowID,
                kind: .browser,
                title: "Navegador Escritorio",
                frame: CGRect(x: 90, y: 54, width: 1020, height: 660),
                zIndex: 1,
                activeTabID: firstTabID
            )
        ]

        self.bookmarks = [
            Bookmark(
                title: "Buscador",
                url: URL(string: "https://duckduckgo.com")!,
                symbolName: "magnifyingglass",
                showInBookmarksBar: true,
                pinnedToDock: false,
                sortOrder: 0
            ),
            Bookmark(
                title: "Wikipedia",
                url: URL(string: "https://www.wikipedia.org")!,
                symbolName: "book.closed.fill",
                showInBookmarksBar: true,
                pinnedToDock: true,
                sortOrder: 1
            ),
            Bookmark(
                title: "Vídeo Web",
                url: URL(string: "https://www.youtube.com")!,
                symbolName: "play.rectangle.fill",
                showInBookmarksBar: true,
                pinnedToDock: true,
                sortOrder: 2
            ),
            Bookmark(
                title: "Docs Web",
                url: URL(string: "https://docs.google.com")!,
                symbolName: "doc.text.fill",
                showInBookmarksBar: true,
                pinnedToDock: true,
                sortOrder: 3
            ),
            Bookmark(
                title: "Reuniones",
                url: URL(string: "https://meet.google.com")!,
                symbolName: "video.fill",
                showInBookmarksBar: true,
                pinnedToDock: true,
                sortOrder: 4
            )
        ]

        self.downloads = [
            DownloadItem(
                tabID: firstTabID,
                filename: "Guia_Inicio_Rapido.pdf",
                sourceURL: URL(string: "https://example.com/guia.pdf")!,
                localRelativePath: "Downloads/Guia_Inicio_Rapido.pdf",
                sizeBytes: 245_760,
                status: .completed,
                progress: 1.0
            )
        ]
    }

    public func loadDisplayProfile(screenIdentifier: String) async throws -> DisplayProfile {
        if let existing = profiles[screenIdentifier] {
            return existing
        }
        let created = DisplayProfile(screenIdentifier: screenIdentifier)
        profiles[screenIdentifier] = created
        return created
    }

    public func saveDisplayProfile(_ profile: DisplayProfile) async throws {
        profiles[profile.screenIdentifier] = profile
    }

    public func loadPeripheralConfig() async throws -> PeripheralConfig {
        peripheralConfig
    }

    public func savePeripheralConfig(_ config: PeripheralConfig) async throws {
        peripheralConfig = config
    }

    public func loadWindows() async throws -> [DesktopWindow] {
        windows
    }

    public func saveWindows(_ windows: [DesktopWindow]) async throws {
        self.windows = windows
    }

    public func loadTabs() async throws -> [BrowserTab] {
        tabs
    }

    public func saveTabs(_ tabs: [BrowserTab]) async throws {
        self.tabs = tabs
    }

    public func loadBookmarks() async throws -> [Bookmark] {
        bookmarks
    }

    public func saveBookmarks(_ bookmarks: [Bookmark]) async throws {
        self.bookmarks = bookmarks
    }

    public func loadDownloads() async throws -> [DownloadItem] {
        downloads
    }

    public func saveDownloads(_ downloads: [DownloadItem]) async throws {
        self.downloads = downloads
    }

    public func hasCompletedOnboarding() async -> Bool {
        onboardingDone
    }

    public func setCompletedOnboarding(_ completed: Bool) async {
        onboardingDone = completed
    }
}

// MARK: - Hardware Capability & System Permissions

@MainActor
public final class SystemDisplayCapabilityService: DisplayCapabilityServiceProtocol {
    public init() {}

    public func evaluateHardwareSupport() -> HardwareVideoSupport {
        let idiom = UIDevice.current.userInterfaceIdiom
        if idiom == .pad {
            return .supported(reason: "iPad compatible con salida de vídeo USB-C/adaptador o AirPlay.")
        }
        return .supported(reason: "Conecta un monitor mediante cable USB-C/adaptador HDMI o AirPlay.")
    }
}

@MainActor
public final class SystemPermissionsService: PermissionsServiceProtocol {
    public init() {}

    public func permissionState(for kind: MediaPermissionKind) -> PermissionAccessState {
        let mediaType: AVMediaType = kind == .microphone ? .audio : .video
        switch AVCaptureDevice.authorizationStatus(for: mediaType) {
        case .authorized: return .authorized
        case .denied, .restricted: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }

    public func requestPermission(for kind: MediaPermissionKind) async -> PermissionAccessState {
        let mediaType: AVMediaType = kind == .microphone ? .audio : .video
        let granted = await AVCaptureDevice.requestAccess(for: mediaType)
        return granted ? .authorized : .denied
    }
}

// MARK: - Stub Billing Service (swapped for StoreKit 2 in /replica-backend)

public actor StubBillingService: BillingServiceProtocol {
    private var currentState: EntitlementState

    public init(initialEntitlement: EntitlementState = EntitlementState()) {
        self.currentState = initialEntitlement
    }

    public func loadAvailablePlans() async throws -> [PlanProduct] {
        [
            PlanProduct(
                id: "com.spanpane.yearly",
                tier: .yearly,
                title: "Plan Anual",
                subtitle: "Incluye 7 días de prueba sin coste (-50 %)",
                formattedPrice: "7,49 €/año",
                priceCents: 749,
                badgeText: "50 % DTO"
            ),
            PlanProduct(
                id: "com.spanpane.lifetime",
                tier: .lifetime,
                title: "Licencia Permanente",
                subtitle: "Pago único sin renovaciones (-50 %)",
                formattedPrice: "12,49 €",
                priceCents: 1249,
                badgeText: "50 % DTO"
            )
        ]
    }

    public func currentEntitlement() async throws -> EntitlementState {
        currentState
    }

    public func purchase(productID: String) async throws -> EntitlementState {
        let tier: SubscriptionTier
        let expiry: Date?
        switch productID {
        case "com.spanpane.yearly":
            tier = .yearly
            expiry = Calendar.current.date(byAdding: .year, value: 1, to: Date())
        case "com.spanpane.lifetime":
            tier = .lifetime
            expiry = nil
        default:
            tier = .weekly
            expiry = Calendar.current.date(byAdding: .day, value: 7, to: Date())
        }
        currentState = EntitlementState(tier: tier, status: .active, expiresAt: expiry, lastVerifiedAt: Date())
        return currentState
    }

    public func restorePurchases() async throws -> EntitlementState {
        currentState.lastVerifiedAt = Date()
        return currentState
    }
}
