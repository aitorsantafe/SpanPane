import GameController
import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    let coordinator: DesktopCoordinator
    private let sqliteRepo: SQLiteLocalRepository?
    private let billingService: StoreKitBillingService
    private let maintenanceJobs = MaintenanceJobsService()
    private var peripheralObservers: [NSObjectProtocol] = []
    private var displayObservers: [NSObjectProtocol] = []
    private var boundMouseIDs: Set<ObjectIdentifier> = []
    private var displayRescanTask: Task<Void, Never>?

    weak var primaryCompanionScene: UIWindowScene?
    private weak var activeExternalScene: UIWindowScene?
    private var fallbackExternalWindow: UIWindow?
    private var fallbackExternalScreenID: ObjectIdentifier?
    private var externalAccessoryRegistration: AnyObject?

    override init() {
        if ProcessInfo.processInfo.arguments.contains("--uitesting-reset") {
            UserDefaults.standard.removeObject(forKey: "com.externaldesk.onboarding.completed")
        }
        let repo = try? SQLiteLocalRepository()
        self.sqliteRepo = repo
        let localRepository: any LocalRepositoryProtocol = repo ?? InMemoryLocalRepository()
        let storeKitService = StoreKitBillingService(sqliteRepo: repo)
        self.billingService = storeKitService

        self.coordinator = DesktopCoordinator(
            repository: localRepository,
            capabilityService: SystemDisplayCapabilityService(),
            permissionsService: SystemPermissionsService(),
            billingService: storeKitService
        )
        super.init()
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        observeHardwarePeripherals()
        observeDisplayLifecycle()
        maintenanceJobs.runStartupJobs(sqliteRepo: sqliteRepo, coordinator: coordinator)

        let coord = coordinator
        coord.onRefreshDisplaysRequested = { [weak self] in
            self?.reconcileExternalDisplays()
        }

        Task {
            await billingService.startObservingTransactions { newState in
                Task { @MainActor in
                    coord.applyEntitlementUpdate(newState)
                }
            }
        }

        Task { @MainActor [weak self] in
            self?.reconcileExternalDisplays()
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if Self.isExternalDisplayRole(connectingSceneSession.role) {
            let config = UISceneConfiguration(
                name: connectingSceneSession.role == .windowExternalDisplayNonInteractive
                    ? "External Display Configuration"
                    : "External Display Legacy Configuration",
                sessionRole: connectingSceneSession.role
            )
            config.delegateClass = ExternalDisplaySceneDelegate.self
            return config
        }

        let config = UISceneConfiguration(
            name: "Default Configuration",
            sessionRole: connectingSceneSession.role
        )
        config.delegateClass = CompanionSceneDelegate.self
        return config
    }

    nonisolated private static func isExternalDisplayRole(_ role: UISceneSession.Role) -> Bool {
        role == .windowExternalDisplayNonInteractive || role == .windowExternalDisplay
    }

    // MARK: - Display Detection & Mirroring Fallback

    private func observeDisplayLifecycle() {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            UIScene.willConnectNotification,
            UIScene.didActivateNotification,
            UIScene.didDisconnectNotification,
            UIApplication.didBecomeActiveNotification,
            UIApplication.willEnterForegroundNotification,
            UIScreen.didConnectNotification,
            UIScreen.didDisconnectNotification,
            UIScreen.modeDidChangeNotification
        ]

        for name in names {
            displayObservers.append(
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.reconcileExternalDisplays()
                    }
                }
            )
        }

        displayObservers.append(
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.stopForegroundRescan()
                }
            }
        )
        startForegroundRescan()
    }

    @MainActor
    private func startForegroundRescan() {
        guard displayRescanTask == nil else { return }
        displayRescanTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, let self else { break }
                if UIApplication.shared.applicationState == .active {
                    self.reconcileExternalDisplays()
                }
            }
        }
    }

    @MainActor
    private func stopForegroundRescan() {
        displayRescanTask?.cancel()
        displayRescanTask = nil
    }

    @MainActor
    func handleExternalSceneConnected(_ windowScene: UIWindowScene, session: UISceneSession) {
        activeExternalScene = windowScene
        clearFallbackExternalWindow()
        let bounds = windowScene.screen.bounds
        let fps = windowScene.screen.maximumFramesPerSecond
        coordinator.markExternalDisplayConnected(
            identifier: session.persistentIdentifier,
            name: "Monitor Externo",
            resolution: bounds.size,
            refreshRate: fps
        )
        updateDisplayDiagnostics()
        Task {
            await coordinator.attachExternalDisplay(
                identifier: session.persistentIdentifier,
                name: "Monitor Externo",
                resolution: bounds.size,
                refreshRate: fps
            )
        }
    }

    @MainActor
    func handleExternalSceneDisconnected(_ windowScene: UIWindowScene) {
        if activeExternalScene === windowScene {
            activeExternalScene = nil
        }
        reconcileExternalDisplays()
    }

    @MainActor
    func reconcileExternalDisplays() {
        let shouldExtend = coordinator.displayOutputMode == .extendDesktop

        if #available(iOS 27.0, *), let reg = externalAccessoryRegistration as? UISceneAccessoryRegistration {
            if reg.isEnabled != shouldExtend {
                reg.isEnabled = shouldExtend
            }
        }

        if !shouldExtend {
            clearFallbackExternalWindow()
            for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                where Self.isExternalDisplayRole(scene.session.role) {
                scene.windows.forEach { $0.isHidden = true }
            }
            updateDisplayDiagnostics()
            return
        }

        let connectedWindowScenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let mainScreen = primaryCompanionScene?.screen ?? connectedWindowScenes.first(where: {
            $0.session.role == .windowApplication
        })?.screen ?? UIScreen.screens.first

        // 1. Prefer UIWindowScene external display sessions when iOS provides one.
        if let externalScene = connectedWindowScenes.first(where: {
            Self.isExternalDisplayRole($0.session.role)
        }) ?? connectedWindowScenes.first(where: {
            mainScreen != nil && $0.screen !== mainScreen
        }) {
            activeExternalScene = externalScene
            externalScene.windows.forEach { $0.isHidden = false }
            clearFallbackExternalWindow()
            let bounds = externalScene.screen.bounds
            let fps = externalScene.screen.maximumFramesPerSecond
            if case .disconnected = coordinator.externalDisplay {
                coordinator.markExternalDisplayConnected(
                    identifier: externalScene.session.persistentIdentifier,
                    name: "Monitor Externo",
                    resolution: bounds.size,
                    refreshRate: fps
                )
            }
            updateDisplayDiagnostics()
            return
        }

        // 2. Fallback for HDMI adapters / iPad Mirror Display where iOS exposes a second UIScreen instead of a UIScene.
        if let mainScreen, let secondaryScreen = UIScreen.screens.first(where: { $0 !== mainScreen }) {
            let screenID = ObjectIdentifier(secondaryScreen)
            if fallbackExternalScreenID != screenID || fallbackExternalWindow == nil {
                let window = UIWindow(frame: secondaryScreen.bounds)
                window.screen = secondaryScreen
                window.backgroundColor = .black
                window.rootViewController = UIHostingController(
                    rootView: ExternalDesktopView(coordinator: coordinator)
                )
                window.isHidden = false
                fallbackExternalWindow = window
                fallbackExternalScreenID = screenID
            } else if let existing = fallbackExternalWindow {
                existing.frame = secondaryScreen.bounds
                existing.isHidden = false
            }

            let bounds = secondaryScreen.bounds
            let fps = secondaryScreen.maximumFramesPerSecond
            let identifier = "hdmi-\(Int(bounds.width))x\(Int(bounds.height))"
            if case .connected(let currentName, let currentRes, _) = coordinator.externalDisplay,
               currentName == "Monitor Externo HDMI",
               currentRes == bounds.size {
                // Already synced for this HDMI screen; avoid resetting cursor state on rescan.
            } else {
                coordinator.markExternalDisplayConnected(
                    identifier: identifier,
                    name: "Monitor Externo HDMI",
                    resolution: bounds.size,
                    refreshRate: fps
                )
            }
            updateDisplayDiagnostics()
            return
        }

        // 3. No external scene and no secondary UIScreen detected.
        clearFallbackExternalWindow()
        if case .connected = coordinator.externalDisplay {
            Task {
                await coordinator.detachExternalDisplay()
            }
        }
        updateDisplayDiagnostics()
    }

    @MainActor
    private func clearFallbackExternalWindow() {
        fallbackExternalWindow?.isHidden = true
        fallbackExternalWindow = nil
        fallbackExternalScreenID = nil
    }

    @MainActor
    func registerExternalDisplayAccessoryIfSupported(on viewController: UIViewController) {
        if #available(iOS 27.0, *) {
            if let existing = externalAccessoryRegistration as? UISceneAccessoryRegistration {
                existing.isEnabled = true
                updateDisplayDiagnostics()
                return
            }
            let config = UISceneConfiguration(
                name: "External Display Configuration",
                sessionRole: .windowExternalDisplayNonInteractive
            )
            config.delegateClass = ExternalDisplaySceneDelegate.self
            let accessory = UISceneAccessory.externalNonInteractive(sceneConfiguration: config)
            let registration = viewController.registerSceneAccessory(accessory)
            registration.isEnabled = true
            externalAccessoryRegistration = registration
            updateDisplayDiagnostics()
        }
    }

    @MainActor
    private func updateDisplayDiagnostics() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let sceneSummary = scenes.map { scene in
            let r = scene.screen.bounds.size
            return "\(scene.session.role.rawValue) (\(Int(r.width))×\(Int(r.height)))"
        }.joined(separator: ", ")

        let screens = UIScreen.screens
        let screenSummary = screens.enumerated().map { idx, scr in
            let sz = scr.bounds.size
            let mirror = scr.mirrored != nil ? " espejo" : ""
            return "#\(idx) \(Int(sz.width))×\(Int(sz.height))@\(scr.maximumFramesPerSecond)Hz\(mirror)"
        }.joined(separator: ", ")

        var accessoryInfo = ""
        if #available(iOS 27.0, *) {
            if let reg = externalAccessoryRegistration as? UISceneAccessoryRegistration {
                accessoryInfo = " | Accessory27: avail=\(reg.isAvailable) enabled=\(reg.isEnabled)"
            } else {
                accessoryInfo = " | Accessory27: no-reg"
            }
        }

        coordinator.updateDisplayDiagnostics(
            "Escenas (\(scenes.count)): \(sceneSummary.isEmpty ? "ninguna" : sceneSummary) | UIScreen (\(screens.count)): \(screenSummary.isEmpty ? "ninguna" : screenSummary)\(accessoryInfo)"
        )
    }

    // MARK: - Physical Peripherals

    private func observeHardwarePeripherals() {
        let center = NotificationCenter.default
        let updateStatus: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            self.coordinator.isPhysicalKeyboardConnected = GCKeyboard.coalesced != nil
            self.coordinator.isGameControllerConnected = !GCController.controllers().isEmpty
            let mice = GCMouse.mice()
            self.coordinator.isPhysicalMouseConnected = !mice.isEmpty || GCMouse.current != nil
            for mouse in mice {
                self.bindMouseInput(mouse)
            }
            if let current = GCMouse.current {
                self.bindMouseInput(current)
            }
            if let keyboard = GCKeyboard.coalesced {
                self.bindKeyboardShortcuts(keyboard)
            }
            if self.coordinator.isPhysicalMouseConnected,
               !self.coordinator.userDisabledPointerLock,
               self.coordinator.externalDisplay.isConnected
                || self.coordinator.activeSheet == .trackpadMode
                || self.coordinator.activeSheet == .secondaryMonitorMode {
                self.coordinator.isPointerLockRequested = true
            }
            if let scene = self.primaryCompanionScene {
                self.coordinator.isPointerLockedBySystem = scene.pointerLockState?.isLocked ?? false
            }
        }
        updateStatus()

        let peripheralNotifications: [Notification.Name] = [
            .GCControllerDidConnect,
            .GCControllerDidDisconnect,
            .GCKeyboardDidConnect,
            .GCKeyboardDidDisconnect,
            .GCMouseDidConnect,
            .GCMouseDidBecomeCurrent,
            .GCMouseDidStopBeingCurrent
        ]
        for name in peripheralNotifications {
            peripheralObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in updateStatus() }
            })
        }

        peripheralObservers.append(center.addObserver(forName: .GCMouseDidDisconnect, object: nil, queue: .main) { [weak self] notification in
            let disconnectedID = (notification.object as? GCMouse).map(ObjectIdentifier.init)
            Task { @MainActor in
                if let disconnectedID {
                    self?.boundMouseIDs.remove(disconnectedID)
                }
                updateStatus()
            }
        })

        peripheralObservers.append(center.addObserver(forName: UIPointerLockState.didChangeNotification, object: nil, queue: .main) { [weak self] notification in
            let locked = (notification.userInfo?[UIPointerLockState.sceneUserInfoKey] as? UIScene)?.pointerLockState?.isLocked
                ?? (notification.object as? UIWindowScene)?.pointerLockState?.isLocked
            Task { @MainActor in
                if let locked {
                    self?.coordinator.isPointerLockedBySystem = locked
                } else if let scene = self?.primaryCompanionScene {
                    self?.coordinator.isPointerLockedBySystem = scene.pointerLockState?.isLocked ?? false
                }
            }
        })
    }

    @MainActor
    private func bindMouseInput(_ mouse: GCMouse) {
        let id = ObjectIdentifier(mouse)
        guard !boundMouseIDs.contains(id), let input = mouse.mouseInput else { return }
        boundMouseIDs.insert(id)
        mouse.handlerQueue = .main
        input.mouseMovedHandler = { [weak self] _, deltaX, deltaY in
            Task { @MainActor in
                self?.coordinator.mouseMoveEventCount += 1
                self?.coordinator.moveCursor(by: CGVector(dx: CGFloat(deltaX), dy: CGFloat(-deltaY)))
            }
        }
        input.leftButton.pressedChangedHandler = { [weak self] _, _, isPressed in
            if isPressed {
                Task { @MainActor in
                    self?.coordinator.mouseButtonEventCount += 1
                    self?.coordinator.dispatchClick(button: .left)
                }
            }
        }
        input.rightButton?.pressedChangedHandler = { [weak self] _, _, isPressed in
            if isPressed {
                Task { @MainActor in
                    self?.coordinator.mouseButtonEventCount += 1
                    self?.coordinator.dispatchClick(button: .right)
                }
            }
        }
        input.scroll.valueChangedHandler = { [weak self] _, xValue, yValue in
            Task { @MainActor in
                self?.coordinator.dispatchScroll(delta: CGVector(dx: CGFloat(xValue) * 12, dy: CGFloat(yValue) * 12))
            }
        }
    }

    @MainActor
    private func bindKeyboardShortcuts(_ keyboard: GCKeyboard) {
        keyboard.keyboardInput?.keyChangedHandler = { [weak self] input, _, keyCode, pressed in
            guard pressed else { return }
            let optionPressed = input.button(forKeyCode: .leftAlt)?.isPressed == true ||
                input.button(forKeyCode: .rightAlt)?.isPressed == true
            if optionPressed && keyCode == .spacebar {
                Task { @MainActor in
                    self?.coordinator.toggleSmartSearch()
                }
            }
        }
    }
}

@MainActor
final class CompanionSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene,
              let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }

        // If iPadOS extended desktop opens a secondary application scene on an external screen, render desktop there.
        if let primary = appDelegate.primaryCompanionScene, primary.screen !== windowScene.screen {
            let extWindow = UIWindow(windowScene: windowScene)
            extWindow.frame = windowScene.coordinateSpace.bounds
            extWindow.backgroundColor = .black
            extWindow.rootViewController = UIHostingController(
                rootView: ExternalDesktopView(coordinator: appDelegate.coordinator)
            )
            self.window = extWindow
            extWindow.isHidden = false
            appDelegate.handleExternalSceneConnected(windowScene, session: session)
            return
        }

        appDelegate.primaryCompanionScene = windowScene
        let window = UIWindow(windowScene: windowScene)
        let rootVC = CompanionHostingController(
            coordinator: appDelegate.coordinator,
            rootView: RootCompanionShellView(coordinator: appDelegate.coordinator)
        )
        appDelegate.coordinator.onPointerLockPreferenceChanged = { [weak rootVC] in
            rootVC?.setNeedsUpdateOfPrefersPointerLocked()
        }
        window.rootViewController = rootVC
        self.window = window
        window.makeKeyAndVisible()
        appDelegate.registerExternalDisplayAccessoryIfSupported(on: rootVC)
        appDelegate.reconcileExternalDisplays()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.reconcileExternalDisplays()
        window?.rootViewController?.setNeedsUpdateOfPrefersPointerLocked()
    }
}

@MainActor
private final class CompanionHostingController: UIHostingController<RootCompanionShellView> {
    private let coordinator: DesktopCoordinator
    private var lastHoverPoint: CGPoint?
    private var lastPanTranslation: CGPoint = .zero

    init(coordinator: DesktopCoordinator, rootView: RootCompanionShellView) {
        self.coordinator = coordinator
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    @MainActor required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var prefersPointerLocked: Bool {
        coordinator.isPointerLockRequested
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let indirectType = NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)

        let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleIndirectHover(_:)))
        hover.allowedTouchTypes = [indirectType]
        view.addGestureRecognizer(hover)

        let indirectPan = UIPanGestureRecognizer(target: self, action: #selector(handleIndirectPan(_:)))
        indirectPan.allowedTouchTypes = [indirectType]
        indirectPan.cancelsTouchesInView = false
        view.addGestureRecognizer(indirectPan)

        let indirectTap = UITapGestureRecognizer(target: self, action: #selector(handleIndirectTap(_:)))
        indirectTap.allowedTouchTypes = [indirectType]
        indirectTap.cancelsTouchesInView = false
        view.addGestureRecognizer(indirectTap)
    }

    @objc private func handleIndirectHover(_ recognizer: UIHoverGestureRecognizer) {
        guard !coordinator.isPointerLockedBySystem,
              coordinator.activeSheet == .trackpadMode || coordinator.externalDisplay.isConnected else {
            lastHoverPoint = nil
            return
        }
        let point = recognizer.location(in: view)
        switch recognizer.state {
        case .began:
            lastHoverPoint = point
        case .changed:
            if let prev = lastHoverPoint {
                let delta = CGVector(dx: (point.x - prev.x) * 2.2, dy: (point.y - prev.y) * 2.2)
                if abs(delta.dx) > 0.01 || abs(delta.dy) > 0.01 {
                    coordinator.mouseMoveEventCount += 1
                    coordinator.moveCursor(by: delta)
                }
            }
            lastHoverPoint = point
        default:
            lastHoverPoint = nil
        }
    }

    @objc private func handleIndirectPan(_ recognizer: UIPanGestureRecognizer) {
        guard !coordinator.isPointerLockedBySystem,
              coordinator.activeSheet == .trackpadMode || coordinator.externalDisplay.isConnected else {
            lastPanTranslation = .zero
            return
        }
        let translation = recognizer.translation(in: view)
        switch recognizer.state {
        case .began:
            lastPanTranslation = translation
        case .changed:
            let delta = CGVector(
                dx: (translation.x - lastPanTranslation.x) * 2.2,
                dy: (translation.y - lastPanTranslation.y) * 2.2
            )
            if abs(delta.dx) > 0.01 || abs(delta.dy) > 0.01 {
                coordinator.mouseMoveEventCount += 1
                coordinator.moveCursor(by: delta)
            }
            lastPanTranslation = translation
        default:
            lastPanTranslation = .zero
        }
    }

    @objc private func handleIndirectTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended,
              !coordinator.isPointerLockedBySystem,
              coordinator.activeSheet == .trackpadMode || coordinator.externalDisplay.isConnected else { return }
        coordinator.mouseButtonEventCount += 1
        coordinator.dispatchClick(button: .left)
    }
}

@MainActor
final class ExternalDisplaySceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene,
              let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }

        let externalWindow = UIWindow(windowScene: windowScene)
        externalWindow.frame = windowScene.coordinateSpace.bounds
        externalWindow.backgroundColor = .black
        externalWindow.rootViewController = UIHostingController(
            rootView: ExternalDesktopView(coordinator: appDelegate.coordinator)
        )
        self.window = externalWindow
        externalWindow.isHidden = false

        appDelegate.handleExternalSceneConnected(windowScene, session: session)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        guard let windowScene = scene as? UIWindowScene,
              let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.handleExternalSceneConnected(windowScene, session: windowScene.session)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        guard let windowScene = scene as? UIWindowScene,
              let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        self.window = nil
        appDelegate.handleExternalSceneDisconnected(windowScene)
    }
}
