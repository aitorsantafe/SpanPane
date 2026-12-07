import CoreGraphics
import Foundation
import Testing
@testable import ExternalDesk

@MainActor
private final class MockCapabilityService: DisplayCapabilityServiceProtocol {
    func evaluateHardwareSupport() -> HardwareVideoSupport {
        .supported(reason: "Test hardware")
    }
}

@MainActor
private final class MockPermissionsService: PermissionsServiceProtocol {
    var micState: PermissionAccessState = .notDetermined
    var camState: PermissionAccessState = .notDetermined

    func permissionState(for kind: MediaPermissionKind) -> PermissionAccessState {
        kind == .microphone ? micState : camState
    }

    func requestPermission(for kind: MediaPermissionKind) async -> PermissionAccessState {
        if kind == .microphone {
            micState = .authorized
            return .authorized
        } else {
            camState = .denied
            return .denied
        }
    }
}

@Suite("ExternalDesk Core Loop & SQLite Persistence Tests")
struct ExternalDeskTests {
    @MainActor
    private func makeCoordinator() -> DesktopCoordinator {
        DesktopCoordinator(
            repository: InMemoryLocalRepository(),
            capabilityService: MockCapabilityService(),
            permissionsService: MockPermissionsService(),
            billingService: StubBillingService()
        )
    }

    @Test("Bootstrap loads seed window, tabs, bookmarks and opens onboarding when not completed")
    @MainActor
    func bootstrapLoadsInitialState() async {
        let coordinator = makeCoordinator()
        await coordinator.bootstrap()

        #expect(coordinator.windows.count == 1)
        #expect(coordinator.tabs.count == 2)
        #expect(!coordinator.bookmarks.isEmpty)
        #expect(coordinator.activeSheet == .onboarding)
    }

    @Test("Window frame clamping enforces minimum dimensions and screen bounds")
    @MainActor
    func windowClamping() async {
        let coordinator = makeCoordinator()
        await coordinator.attachExternalDisplay(
            identifier: "ext-1",
            name: "Monitor Test",
            resolution: CGSize(width: 1280, height: 720),
            refreshRate: 60
        )

        let clamped = coordinator.clampFrame(CGRect(x: -50, y: -10, width: 100, height: 120))
        #expect(clamped.minX >= 0)
        #expect(clamped.minY >= 28)
        #expect(clamped.width >= 280)
        #expect(clamped.height >= 220)
    }

    @Test("URL normalization handles domains, schemes and search queries")
    @MainActor
    func urlNormalization() {
        let coordinator = makeCoordinator()

        #expect(coordinator.normalizeInputToURL("https://apple.com")?.absoluteString == "https://apple.com")
        #expect(coordinator.normalizeInputToURL("wikipedia.org")?.absoluteString == "https://wikipedia.org")
        #expect(coordinator.normalizeInputToURL("swift concurrency")?.absoluteString == "https://duckduckgo.com/?q=swift%20concurrency")
        #expect(coordinator.normalizeInputToURL("   ") == nil)
    }

    @Test("Virtual cursor stays bounded within external display resolution")
    @MainActor
    func cursorClamping() async {
        let coordinator = makeCoordinator()
        await coordinator.attachExternalDisplay(
            identifier: "ext-1",
            name: "Monitor Test",
            resolution: CGSize(width: 1280, height: 720),
            refreshRate: 60
        )

        coordinator.moveCursor(by: CGVector(dx: 5000, dy: 5000))
        #expect(coordinator.cursorPosition.x <= 1280)
        #expect(coordinator.cursorPosition.y <= 720)

        coordinator.moveCursor(by: CGVector(dx: -9999, dy: -9999))
        #expect(coordinator.cursorPosition.x >= 0)
        #expect(coordinator.cursorPosition.y >= 0)
    }

    @Test("Stub purchase upgrades entitlement tier")
    @MainActor
    func purchaseFlow() async throws {
        let coordinator = makeCoordinator()
        await coordinator.bootstrap()

        try await coordinator.purchasePlan(productID: "com.spanpane.lifetime")
        #expect(coordinator.entitlement.tier == .lifetime)
        #expect(coordinator.entitlement.isUnlocked)
    }

    @Test("SQLiteLocalRepository persists profiles, windows and cascades tab deletion")
    func sqlitePersistenceAndCascade() async throws {
        let tempDB = FileManager.default.temporaryDirectory
            .appendingPathComponent("externaldesk-test-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: tempDB) }

        let repo = try SQLiteLocalRepository(databaseURL: tempDB)

        let seedWindows = try await repo.loadWindows()
        let seedTabs = try await repo.loadTabs()
        #expect(seedWindows.count == 1)
        #expect(seedTabs.count == 1)

        var profile = try await repo.loadDisplayProfile(screenIdentifier: "monitor-4k")
        profile.targetFPS = 120
        profile.overscanInset = 12
        try await repo.saveDisplayProfile(profile)

        let reloaded = try await repo.loadDisplayProfile(screenIdentifier: "monitor-4k")
        #expect(reloaded.targetFPS == 120)
        #expect(reloaded.overscanInset == 12)

        // Removing window should remove its tabs via cascade/save
        try await repo.saveWindows([])
        let remainingTabs = try await repo.loadTabs()
        #expect(remainingTabs.isEmpty)
    }

    @Test("Virtual desktops isolate windows and switch cleanly")
    @MainActor
    func virtualDesktops() async {
        let coordinator = makeCoordinator()
        await coordinator.bootstrap()
        #expect(coordinator.visibleDesktopWindows.count == 1)

        coordinator.addDesktop()
        #expect(coordinator.desktops.count == 2)
        #expect(coordinator.visibleDesktopWindows.isEmpty)

        coordinator.openBrowserWindow(title: "Desktop 2 Browser")
        #expect(coordinator.visibleDesktopWindows.count == 1)

        coordinator.switchDesktop(DesktopWindow.defaultDesktopID)
        #expect(coordinator.visibleDesktopWindows.count == 1)
    }

    @Test("SmartEvaluator calculates math and converts units")
    func smartEvaluator() {
        #expect(SmartEvaluator.evaluate("25 * 4 + 10")?.result == "110")
        #expect(SmartEvaluator.evaluate("5 km a m")?.result == "5000 m")
        #expect(SmartEvaluator.evaluate("100 c a f")?.result == "212.0 °F")
    }

    @Test("BrowserImporterService parses HTML bookmarks and CSV passwords")
    func browserImporter() {
        let html = """
        <DL><p>
          <DT><A HREF="https://swift.org">Swift.org</A>
          <DT><A HREF="https://webkit.org">WebKit</A>
        </DL><p>
        """
        let bookmarks = BrowserImporterService.parseNetscapeBookmarksHTML(html)
        #expect(bookmarks.count == 2)
        #expect(bookmarks.first?.title == "Swift.org")

        let csv = """
        name,url,username,password
        GitHub,https://github.com,user@example.com,s3cr3t
        """
        let creds = BrowserImporterService.parsePasswordsCSV(csv)
        #expect(creds.count == 1)
        #expect(creds.first?.host == "github.com")
    }

    @Test("Window maximize/minimize/close and closing last tab cleans up window")
    @MainActor
    func windowLifecycleAndLastTabCleanup() async {
        let coordinator = makeCoordinator()
        await coordinator.bootstrap()
        let windowID = try! #require(coordinator.windows.first?.id)

        coordinator.toggleMaximizeWindow(windowID)
        #expect(coordinator.windows.first?.isMaximized == true)

        coordinator.toggleMaximizeWindow(windowID)
        #expect(coordinator.windows.first?.isMaximized == false)

        coordinator.minimizeWindow(windowID)
        #expect(coordinator.visibleDesktopWindows.isEmpty)

        coordinator.focusWindow(windowID)
        #expect(coordinator.visibleDesktopWindows.count == 1)

        // Close both tabs -> window itself should close
        for tab in coordinator.tabs(for: windowID) {
            coordinator.closeTab(tab.id, in: windowID)
        }
        #expect(coordinator.windows.isEmpty)
    }

    @Test("Edge cases: emojis/accents search, portrait rotation, denied media permission, malformed CSV")
    @MainActor
    func edgeAndNegativeCases() async {
        let coordinator = makeCoordinator()
        await coordinator.bootstrap()

        let emojiURL = coordinator.normalizeInputToURL("café ☕ programación")
        #expect(emojiURL?.host == "duckduckgo.com")

        coordinator.displayProfile.orientation = .portrait
        await coordinator.attachExternalDisplay(
            identifier: "ext-rot",
            name: "Monitor Rotado",
            resolution: CGSize(width: 1920, height: 1080),
            refreshRate: 60
        )
        #expect(coordinator.effectiveExternalState.resolution == CGSize(width: 1080, height: 1920))

        // MockPermissionsService denies camera -> camera toggle must leave cameraEnabled = false
        await coordinator.toggleCamera()
        #expect(coordinator.cameraPermission == .denied)
        #expect(coordinator.peripheralConfig.cameraEnabled == false)

        // Mobile fallback reparenting state roundtrip
        coordinator.openMobileFallbackForActiveTab()
        #expect(coordinator.mobileFallbackTabID != nil)
        coordinator.returnFromMobileFallback()
        #expect(coordinator.mobileFallbackTabID == nil)

        // Malformed CSV returns empty without crashing
        #expect(BrowserImporterService.parsePasswordsCSV("header\ninvalid_line\n").isEmpty)
    }

    @Test("Temporary Pro unlock and 50% discounted pricing plans")
    @MainActor
    func temporaryProUnlockAndHalfPricing() async throws {
        let lockedTierState = EntitlementState(tier: .none, status: .expired, expiresAt: nil)
        #expect(lockedTierState.isUnlocked == FeatureFlags.unlockAllProTemporarily)

        let coordinator = makeCoordinator()
        await coordinator.bootstrap()
        #expect(coordinator.entitlement.isUnlocked)
        #expect(coordinator.availablePlans.count == 2)
        #expect(coordinator.availablePlans.first(where: { $0.id == "com.spanpane.yearly" })?.priceCents == 749)
        #expect(coordinator.availablePlans.first(where: { $0.id == "com.spanpane.lifetime" })?.priceCents == 1249)
    }

    @Test("App installer LAN/scheme normalization, cinema mode, output mode and custom wallpaper")
    @MainActor
    func suiteUpgradesAndCinemaMode() async {
        let coordinator = makeCoordinator()
        await coordinator.bootstrap()

        #expect(coordinator.normalizeInputToURL("192.168.1.50:8096")?.absoluteString == "http://192.168.1.50:8096")
        #expect(coordinator.normalizeAppURLOrScheme("jellyfin://")?.absoluteString == "jellyfin://")

        let appURL = URL(string: "http://jellyfin.local:8096")!
        coordinator.addSiteToDock(title: "Jellyfin", url: appURL, symbolName: "play.tv.fill", pinToDock: true)
        #expect(coordinator.bookmarks.contains(where: { $0.title == "Jellyfin" && $0.pinnedToDock }))
        if let installed = coordinator.bookmarks.first(where: { $0.url == appURL }) {
            coordinator.removeBookmark(id: installed.id)
        }
        #expect(!coordinator.bookmarks.contains(where: { $0.url == appURL }))

        coordinator.toggleCinemaMode()
        #expect(coordinator.isCinemaMode)
        coordinator.toggleCinemaMode()
        #expect(!coordinator.isCinemaMode)

        coordinator.displayOutputMode = .mirrorDevice
        #expect(coordinator.displayOutputMode == .mirrorDevice)
        coordinator.displayOutputMode = .extendDesktop

        coordinator.setCustomWallpaper(imageData: Data([0xFF, 0xD8, 0xFF]))
        #expect(coordinator.displayProfile.wallpaper == .customPhoto)
        #expect(coordinator.customWallpaperData == Data([0xFF, 0xD8, 0xFF]))
    }

    @Test("CursorState isolation, DesktopHitRegistry priority and pointer lock callback")
    @MainActor
    func cursorStateHitRegistryAndPointerLock() async {
        let coordinator = makeCoordinator()
        await coordinator.attachExternalDisplay(
            identifier: "ext-hit",
            name: "Monitor Hit",
            resolution: CGSize(width: 1280, height: 720),
            refreshRate: 60
        )

        var backgroundTapped = false
        var foregroundTapped = false
        coordinator.hitRegistry.register(
            id: "bg-btn",
            frame: CGRect(x: 100, y: 100, width: 80, height: 40),
            zIndex: 10
        ) {
            backgroundTapped = true
        }
        coordinator.hitRegistry.register(
            id: "fg-btn",
            frame: CGRect(x: 110, y: 105, width: 50, height: 30),
            zIndex: 50
        ) {
            foregroundTapped = true
        }

        coordinator.cursorPosition = CGPoint(x: 120, y: 120)
        coordinator.dispatchClick(button: .left)
        #expect(foregroundTapped)
        #expect(!backgroundTapped)
        #expect(coordinator.pendingClickToken == nil)

        var lockUpdates = 0
        coordinator.onPointerLockPreferenceChanged = { lockUpdates += 1 }
        coordinator.isPointerLockRequested = true
        #expect(lockUpdates == 1)

        // Absolute cursor mapping for 1:1 interactive remote mirror canvas
        coordinator.moveCursorAbsolute(to: CGPoint(x: 960, y: 540))
        #expect(coordinator.cursorPosition == CGPoint(x: 960, y: 540))
        coordinator.moveCursorAbsolute(to: CGPoint(x: 9999, y: -50))
        #expect(coordinator.cursorPosition.x <= 1280)
        #expect(coordinator.cursorPosition.y >= 0)

        // hitRegistry hitTestWithID and non-observable setWebFrame storage
        coordinator.hitRegistry.setWebFrame(CGRect(x: 40, y: 180, width: 900, height: 500), for: UUID())
        coordinator.cursorPosition = CGPoint(x: 120, y: 120)
        coordinator.dispatchClick(button: .left)
        #expect(coordinator.lastClickDiagnostic?.contains("fg-btn") == true)

        // Direct webview click path when clicking inside open browser window (outside native hitRegistry targets)
        let beforePulse = coordinator.cursorState.clickPulseID
        if let firstWin = coordinator.visibleDesktopWindows.first {
            coordinator.cursorPosition = CGPoint(x: firstWin.frame.midX, y: firstWin.frame.midY)
            coordinator.dispatchClick(button: .left)
            #expect(coordinator.cursorState.clickPulseID != beforePulse)
            #expect(coordinator.pendingClickToken != nil)
        }
    }
}
