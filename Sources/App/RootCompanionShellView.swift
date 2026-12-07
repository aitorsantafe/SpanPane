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
        InteractiveDesktopMirrorView(coordinator: coordinator)
    }
}

/// Permite controlar el monitor externo 1:1 desde el iPhone (compatible con AssistiveTouch y dedo) o usar el iPhone como 2ª pantalla.
private struct SecondaryPhoneMonitorView: View {
    @Bindable var coordinator: DesktopCoordinator
    @State private var controlExternalMonitorDirectly = true

    var body: some View {
        VStack(spacing: 0) {
            if coordinator.externalDisplay.isConnected && controlExternalMonitorDirectly {
                controlHeaderBar
                InteractiveDesktopMirrorView(coordinator: coordinator)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ZStack(alignment: .topTrailing) {
                    ExternalDesktopView(
                        coordinator: coordinator,
                        isInteractiveCanvas: !coordinator.externalDisplay.isConnected
                    )
                    controlHeaderBar
                }
            }
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .onAppear {
            controlExternalMonitorDirectly = coordinator.externalDisplay.isConnected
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

    private var controlHeaderBar: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            if coordinator.externalDisplay.isConnected {
                Button {
                    controlExternalMonitorDirectly.toggle()
                } label: {
                    Label(
                        controlExternalMonitorDirectly ? "Control monitor (1:1)" : "2ª Pantalla",
                        systemImage: controlExternalMonitorDirectly ? "cursorarrow.and.square.on.square.dashed" : "ipad.and.iphone"
                    )
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(DesignTokens.Colors.accent.opacity(0.92))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer()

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
                    .font(.system(size: 24))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .padding(DesignTokens.Space.xs)
            }
            .accessibilityLabel("Cerrar pantalla completa")
        }
        .padding(.horizontal, DesignTokens.Space.sm)
        .padding(.vertical, DesignTokens.Space.xs)
        .background(DesignTokens.Colors.surface.opacity(0.92))
    }
}
