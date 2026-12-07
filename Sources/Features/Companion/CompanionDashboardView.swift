import SwiftUI

/// S02 — Dashboard acompañante en iPhone/iPad.
public struct CompanionDashboardView: View {
    @Bindable var coordinator: DesktopCoordinator
    let onNavigateTab: (CompanionTab) -> Void

    @State private var showPermissionGuideAlert = false

    public init(coordinator: DesktopCoordinator, onNavigateTab: @escaping (CompanionTab) -> Void) {
        self.coordinator = coordinator
        self.onNavigateTab = onNavigateTab
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: DesignTokens.Space.sm) {
                headerRow

                StatusCard(
                    title: "Pantalla externa",
                    systemImage: "display",
                    status: displayBadge,
                    onSettingsTap: { onNavigateTab(.settings) }
                )

                Picker("Modo de salida", selection: $coordinator.displayOutputMode) {
                    ForEach(ExternalDisplayOutputMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                StatusCard(
                    title: "Teclado físico",
                    systemImage: "keyboard",
                    status: coordinator.isPhysicalKeyboardConnected
                        ? .connected("Conectado")
                        : .disconnected("Teclado virtual disponible"),
                    onSettingsTap: { onNavigateTab(.settings) }
                )

                StatusCard(
                    title: "Ratón / Trackpad",
                    systemImage: "computermouse",
                    status: coordinator.isPhysicalMouseConnected
                        ? .connected("Conectado")
                        : .disconnected("Trackpad táctil disponible"),
                    onSettingsTap: { onNavigateTab(.settings) }
                )

                StatusCard(
                    title: "Salida de audio",
                    systemImage: "speaker.wave.2.fill",
                    status: .connected(coordinator.audioOutputLabel)
                )

                if coordinator.isGameControllerConnected {
                    StatusCard(
                        title: "Mando de juegos",
                        systemImage: "gamecontroller.fill",
                        status: .connected("Listo para juego en la nube")
                    )
                }

                HStack(spacing: DesignTokens.Space.sm) {
                    QuickToggleTile(
                        title: "Micrófono",
                        systemImage: "mic.fill",
                        state: mapPermission(coordinator.micPermission, enabled: coordinator.peripheralConfig.micEnabled)
                    ) {
                        Task {
                            await coordinator.toggleMicrophone()
                            if coordinator.micPermission == .denied {
                                showPermissionGuideAlert = true
                            }
                        }
                    }

                    QuickToggleTile(
                        title: "Cámara",
                        systemImage: "video.fill",
                        state: mapPermission(coordinator.cameraPermission, enabled: coordinator.peripheralConfig.cameraEnabled)
                    ) {
                        Task {
                            await coordinator.toggleCamera()
                            if coordinator.cameraPermission == .denied {
                                showPermissionGuideAlert = true
                            }
                        }
                    }

                    QuickToggleTile(
                        title: "Bloqueador",
                        systemImage: "shield.fill",
                        state: coordinator.peripheralConfig.adBlockEnabled ? .enabled : .disabled
                    ) {
                        coordinator.toggleAdBlock()
                    }
                }
                .padding(.top, DesignTokens.Space.xxs)

                PrimaryCTA(
                    "Abrir modo Trackpad y Escritorio",
                    systemImage: "computermouse.fill",
                    variant: .primary,
                    size: .lg
                ) {
                    coordinator.activeSheet = .trackpadMode
                }
                .padding(.top, DesignTokens.Space.xs)

                if !coordinator.externalDisplay.isConnected {
                    PrimaryCTA(
                        "Buscar monitor HDMI / AirPlay",
                        systemImage: "arrow.clockwise",
                        variant: .secondary,
                        size: .md
                    ) {
                        coordinator.refreshExternalDisplayDetection()
                    }

                    PrimaryCTA(
                        coordinator.isSimulatedDisplayActive ? "Ocultar vista previa simulada" : "Probar escritorio sin monitor conectado",
                        systemImage: "rectangle.on.rectangle",
                        variant: .secondary,
                        size: .md
                    ) {
                        coordinator.isSimulatedDisplayActive.toggle()
                    }
                } else {
                    PrimaryCTA(
                        "Usar esta pantalla como 2ª pantalla",
                        systemImage: "ipad.and.iphone",
                        variant: .secondary,
                        size: .md
                    ) {
                        coordinator.activeSheet = .secondaryMonitorMode
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Space.md)
            .padding(.top, DesignTokens.Space.md)
            .padding(.bottom, 100)
            .frame(maxWidth: DesignTokens.Layout.companionMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .alert("Permiso requerido en Ajustes", isPresented: $showPermissionGuideAlert) {
            Button("Entendido", role: .cancel) {}
        } message: {
            Text("Activa el acceso en Ajustes de iOS para utilizar cámara o micrófono en videollamadas web.")
        }
    }

    private var headerRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Panel de control")
                    .font(DesignTokens.Typography.xl)
                    .foregroundStyle(DesignTokens.Colors.text)
                Text(entitlementSubtitle)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            }
            Spacer()
            Button {
                coordinator.activeSheet = .paywall
            } label: {
                Text(coordinator.entitlement.isUnlocked ? "PRO" : "Prueba 7 días")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(DesignTokens.Colors.accent)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Gestionar suscripción")
        }
        .padding(.bottom, DesignTokens.Space.xxs)
    }

    private var entitlementSubtitle: String {
        if FeatureFlags.unlockAllProTemporarily {
            return "Funciones Pro desbloqueadas temporalmente"
        }
        switch coordinator.entitlement.tier {
        case .freeTrial: return "Prueba gratuita activa"
        case .weekly: return "Suscripción semanal activa"
        case .yearly: return "Suscripción anual activa"
        case .lifetime: return "Licencia permanente"
        case .none: return "Modo gratuito limitado"
        }
    }

    private var displayBadge: ConnectionBadgeState {
        switch coordinator.effectiveExternalState {
        case .connected(let name, let resolution, _):
            .connected("\(name) • \(Int(resolution.width))×\(Int(resolution.height))")
        case .disconnected:
            .disconnected("Conecta cable USB-C / HDMI o AirPlay")
        }
    }

    private func mapPermission(_ permission: PermissionAccessState, enabled: Bool) -> QuickToggleTile.PermissionVisualState {
        if permission == .denied { return .denied }
        return enabled ? .enabled : .disabled
    }
}
