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
        maintenanceJobs.runStartupJobs(sqliteRepo: sqliteRepo, coordinator: coordinator)
        let coord = coordinator
        Task {
            await billingService.startObservingTransactions { newState in
                Task { @MainActor in
                    coord.applyEntitlementUpdate(newState)
                }
            }
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            let config = UISceneConfiguration(
                name: "External Display Configuration",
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

    private func observeHardwarePeripherals() {
        let center = NotificationCenter.default
        let updateStatus: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            self.coordinator.isPhysicalKeyboardConnected = GCKeyboard.coalesced != nil
            self.coordinator.isGameControllerConnected = !GCController.controllers().isEmpty
            let mice = GCMouse.mice()
            self.coordinator.isPhysicalMouseConnected = !mice.isEmpty
            for mouse in mice {
                self.bindMouseInput(mouse)
            }
            if let keyboard = GCKeyboard.coalesced {
                self.bindKeyboardShortcuts(keyboard)
            }
        }
        updateStatus()

        peripheralObservers.append(center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { _ in
            Task { @MainActor in updateStatus() }
        })
        peripheralObservers.append(center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { _ in
            Task { @MainActor in updateStatus() }
        })

        peripheralObservers.append(center.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { _ in
            Task { @MainActor in updateStatus() }
        })
        peripheralObservers.append(center.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { _ in
            Task { @MainActor in updateStatus() }
        })
        peripheralObservers.append(center.addObserver(forName: .GCMouseDidConnect, object: nil, queue: .main) { _ in
            Task { @MainActor in updateStatus() }
        })
        peripheralObservers.append(center.addObserver(forName: .GCMouseDidDisconnect, object: nil, queue: .main) { _ in
            Task { @MainActor in updateStatus() }
        })
    }

    @MainActor
    private func bindMouseInput(_ mouse: GCMouse) {
        guard let input = mouse.mouseInput else { return }
        input.mouseMovedHandler = { [weak self] _, deltaX, deltaY in
            Task { @MainActor in
                self?.coordinator.moveCursor(by: CGVector(dx: CGFloat(deltaX), dy: CGFloat(-deltaY)))
            }
        }
        input.leftButton.pressedChangedHandler = { [weak self] _, _, isPressed in
            if isPressed {
                Task { @MainActor in
                    self?.coordinator.dispatchClick(button: .left)
                }
            }
        }
        input.rightButton?.pressedChangedHandler = { [weak self] _, _, isPressed in
            if isPressed {
                Task { @MainActor in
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

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(
            rootView: RootCompanionShellView(coordinator: appDelegate.coordinator)
        )
        self.window = window
        window.makeKeyAndVisible()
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

        let bounds = windowScene.screen.bounds
        let fps = windowScene.screen.maximumFramesPerSecond
        let coordinator = appDelegate.coordinator

        Task {
            await coordinator.attachExternalDisplay(
                identifier: session.persistentIdentifier,
                name: "Monitor Externo",
                resolution: bounds.size,
                refreshRate: fps
            )
        }

        let externalWindow = UIWindow(windowScene: windowScene)
        externalWindow.rootViewController = UIHostingController(
            rootView: ExternalDesktopView(coordinator: coordinator)
        )
        self.window = externalWindow
        externalWindow.isHidden = false
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        Task {
            await appDelegate.coordinator.detachExternalDisplay()
        }
    }
}
