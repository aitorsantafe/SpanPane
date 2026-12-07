import SwiftUI

/// Contenedor raíz del dispositivo anfitrión (`S02`, `S04`, `S05` + sheets `S01`, `S03`, `S06`, `S07`, `S08` 2ª pantalla).
public struct RootCompanionShellView: View {
    @Bindable var coordinator: DesktopCoordinator
    @State private var selectedTab: CompanionTab = .home

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if coordinator.isSimulatedDisplayActive && !coordinator.externalDisplay.isConnected {
                    simulatedExternalPreview
                        .frame(height: 280)
                        .overlay(
                            Rectangle()
                                .stroke(DesignTokens.Colors.borderInput, lineWidth: 1)
                        )
                }

                Group {
                    switch selectedTab {
                    case .home:
                        CompanionDashboardView(coordinator: coordinator) { selectedTab = $0 }
                    case .settings:
                        SettingsView(coordinator: coordinator)
                    case .support:
                        SupportView(coordinator: coordinator)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            FloatingPillTabBar(selection: $selectedTab)
                .padding(.bottom, DesignTokens.Space.sm)

            if coordinator.activeSheet == .trackpadMode {
                TrackpadModeView(coordinator: coordinator)
                    .ignoresSafeArea(.keyboard, edges: .bottom)
                    .transition(.move(edge: .bottom))
                    .zIndex(20)
            } else if coordinator.activeSheet == .secondaryMonitorMode {
                SecondaryPhoneMonitorView(coordinator: coordinator)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(item: modalSheetBinding) { route in
            switch route {
            case .onboarding:
                OnboardingView(coordinator: coordinator)
            case .paywall:
                PaywallView(coordinator: coordinator)
            case .mobileFallback(let tabID):
                MobileFallbackSheet(coordinator: coordinator, tabID: tabID)
            case .trackpadMode, .secondaryMonitorMode:
                EmptyView()
            }
        }
        .task {
            await coordinator.bootstrap()
        }
    }

    private var modalSheetBinding: Binding<CompanionSheetRoute?> {
        Binding(
            get: {
                switch coordinator.activeSheet {
                case .onboarding, .paywall, .mobileFallback:
                    return coordinator.activeSheet
                case .trackpadMode, .secondaryMonitorMode, .none:
                    return nil
                }
            },
            set: { newValue in
                coordinator.activeSheet = newValue
            }
        )
    }

    private var simulatedExternalPreview: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / 1280.0, geo.size.height / 720.0)
            ExternalDesktopView(coordinator: coordinator, isInteractiveCanvas: false)
                .frame(width: 1280, height: 720)
                .scaleEffect(scale, anchor: .center)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .background(DesignTokens.Colors.bg)
    }
}

/// Permite usar la propia pantalla del iPhone/iPad como pantalla completa interactiva (y 2ª pantalla si hay monitor).
private struct SecondaryPhoneMonitorView: View {
    @Bindable var coordinator: DesktopCoordinator

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ExternalDesktopView(
                coordinator: coordinator,
                isInteractiveCanvas: !coordinator.externalDisplay.isConnected
            )

            HStack(spacing: DesignTokens.Space.xs) {
                if coordinator.isPhysicalMouseConnected {
                    Button {
                        coordinator.isPointerLockRequested.toggle()
                        coordinator.userDisabledPointerLock = !coordinator.isPointerLockRequested
                    } label: {
                        Label(
                            coordinator.isPointerLockRequested ? "Ratón capturado" : "Capturar ratón",
                            systemImage: "computermouse.fill"
                        )
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(coordinator.isPointerLockRequested ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(coordinator.isPointerLockRequested ? DesignTokens.Colors.accent : DesignTokens.Colors.surfaceElevated.opacity(0.9))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    if !coordinator.externalDisplay.isConnected {
                        coordinator.isPointerLockRequested = false
                    }
                    coordinator.activeSheet = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(DesignTokens.Colors.text)
                        .padding(DesignTokens.Space.sm)
                }
                .accessibilityLabel("Cerrar pantalla completa")
            }
            .padding(DesignTokens.Space.sm)
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .onAppear {
            if coordinator.isPhysicalMouseConnected && !coordinator.userDisabledPointerLock {
                coordinator.isPointerLockRequested = true
            }
        }
        .onDisappear {
            if !coordinator.externalDisplay.isConnected {
                coordinator.isPointerLockRequested = false
            }
        }
    }
}
