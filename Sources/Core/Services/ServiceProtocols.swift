import CoreGraphics
import Foundation

// MARK: - Local Repository Protocol (swappable with SQLite/GRDB in /replica-backend)

public protocol LocalRepositoryProtocol: Sendable {
    func loadDisplayProfile(screenIdentifier: String) async throws -> DisplayProfile
    func saveDisplayProfile(_ profile: DisplayProfile) async throws

    func loadPeripheralConfig() async throws -> PeripheralConfig
    func savePeripheralConfig(_ config: PeripheralConfig) async throws

    func loadWindows() async throws -> [DesktopWindow]
    func saveWindows(_ windows: [DesktopWindow]) async throws

    func loadTabs() async throws -> [BrowserTab]
    func saveTabs(_ tabs: [BrowserTab]) async throws

    func loadBookmarks() async throws -> [Bookmark]
    func saveBookmarks(_ bookmarks: [Bookmark]) async throws

    func loadDownloads() async throws -> [DownloadItem]
    func saveDownloads(_ downloads: [DownloadItem]) async throws

    func hasCompletedOnboarding() async -> Bool
    func setCompletedOnboarding(_ completed: Bool) async
}

// MARK: - Hardware & Permissions Protocols

@MainActor
public protocol DisplayCapabilityServiceProtocol {
    func evaluateHardwareSupport() -> HardwareVideoSupport
}

@MainActor
public protocol PermissionsServiceProtocol {
    func permissionState(for kind: MediaPermissionKind) -> PermissionAccessState
    func requestPermission(for kind: MediaPermissionKind) async -> PermissionAccessState
}

public enum MediaPermissionKind: Sendable {
    case microphone
    case camera
}

// MARK: - Monetization Protocol (swappable with StoreKit 2 in /replica-backend)

public protocol BillingServiceProtocol: Sendable {
    func loadAvailablePlans() async throws -> [PlanProduct]
    func currentEntitlement() async throws -> EntitlementState
    func purchase(productID: String) async throws -> EntitlementState
    func restorePurchases() async throws -> EntitlementState
}
