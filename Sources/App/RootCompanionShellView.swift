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
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(item: $coordinator.activeSheet) { route in
            switch route {
            case .onboarding:
                OnboardingView(coordinator: coordinator)
            case .trackpadMode:
                TrackpadModeView(coordinator: coordinator)
            case .paywall:
                PaywallView(coordinator: coordinator)
            case .mobileFallback(let tabID):
                MobileFallbackSheet(coordinator: coordinator, tabID: tabID)
            case .secondaryMonitorMode:
                SecondaryPhoneMonitorView(coordinator: coordinator)
            }
        }
        .task {
            await coordinator.bootstrap()
        }
    }

    private var simulatedExternalPreview: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / 1280.0, geo.size.height / 720.0)
            ExternalDesktopView(coordinator: coordinator)
                .frame(width: 1280, height: 720)
                .scaleEffect(scale, anchor: .center)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .background(DesignTokens.Colors.bg)
    }
}

/// Permite usar la propia pantalla del iPhone/iPad como segunda pantalla adicional junto al monitor.
private struct SecondaryPhoneMonitorView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ExternalDesktopView(coordinator: coordinator)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .padding(DesignTokens.Space.md)
            }
        }
    }
}
