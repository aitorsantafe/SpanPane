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
                        ? .connected(coordinator.isPointerLockedBySystem ? "Conectado (Captura activa)" : "Conectado")
                        : .disconnected("Trackpad táctil disponible"),
                    onSettingsTap: { onNavigateTab(.settings) }
                )

                if coordinator.isPhysicalMouseConnected {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: Binding(
                            get: { coordinator.isPointerLockRequested },
                            set: { newValue in
                                coordinator.userDisabledPointerLock = !newValue
                                coordinator.isPointerLockRequested = newValue
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Capturar ratón (USB / Bluetooth)")
                                    .font(DesignTokens.Typography.smMedium)
                                    .foregroundStyle(DesignTokens.Colors.text)
                                Text("Captura: \(coordinator.isPointerLockedBySystem ? "Activa" : (coordinator.isPointerLockRequested ? "Solicitada" : "Inactiva")) • Movs: \(coordinator.mouseMoveEventCount) • Clics: \(coordinator.mouseButtonEventCount)")
                                    .font(DesignTokens.Typography.xs)
                                    .foregroundStyle(DesignTokens.Colors.accent)
                            }
                        }
                        .tint(DesignTokens.Colors.accent)

                        Text("En iPhone, AssistiveTouch limita su puntero gris a la pantalla del iPhone: abre Trackpad o «Controlar monitor (1:1)» y haz clic sobre el espejo interactivo para pulsar directamente en el monitor extendido.")
                            .font(.system(size: 11))
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    .padding(DesignTokens.Space.sm)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                }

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

                PrimaryCTA(
                    coordinator.externalDisplay.isConnected
                        ? "Controlar monitor directo (1:1) / 2ª pantalla"
                        : "Abrir Escritorio a pantalla completa",
                    systemImage: "ipad.and.iphone",
                    variant: .secondary,
                    size: .md
                ) {
                    coordinator.activeSheet = .secondaryMonitorMode
                }

                quickSuitesSection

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
                HStack(spacing: 8) {
                    Text("Panel de control")
                        .font(DesignTokens.Typography.xl)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Text("v1.1.3")
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(DesignTokens.Colors.surfaceElevated)
                        .clipShape(Capsule())
                }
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

    private var quickSuitesSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.xs) {
            Text("Suites y acceso rápido")
                .font(DesignTokens.Typography.smMedium)
                .foregroundStyle(DesignTokens.Colors.text)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: DesignTokens.Space.xs) {
                quickLaunchTile("Suites y Apps", subtitle: "Jellyfin, Plex, IPTV", symbol: "square.grid.2x2.fill") {
                    openDesktopTool(.appDrawer, title: "Aplicaciones")
                }
                quickLaunchTile("Suite Office", subtitle: "GenOffice, Docs, CSV", symbol: "tablecells.fill") {
                    openDesktopTool(.officeViewer, title: "Suite Office")
                }
                quickLaunchTile("Fototeca y Editor", subtitle: "Filtros y recorte", symbol: "photo.on.rectangle.angled") {
                    openDesktopTool(.photos, title: "Fototeca y Editor")
                }
                quickLaunchTile("Fondos de pantalla", subtitle: "Temas y foto propia", symbol: "photo.fill") {
                    onNavigateTab(.settings)
                }
            }
        }
        .padding(.top, DesignTokens.Space.xs)
    }

    private func quickLaunchTile(_ title: String, subtitle: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Space.xs) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .frame(width: 34, height: 34)
                    .background(DesignTokens.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.text)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(DesignTokens.Space.xs)
            .background(DesignTokens.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                    .stroke(DesignTokens.Colors.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func openDesktopTool(_ kind: WindowKind, title: String) {
        coordinator.openBuiltInApp(kind, title: title)
        if !coordinator.externalDisplay.isConnected {
            coordinator.activeSheet = .secondaryMonitorMode
        }
    }

    private func mapPermission(_ permission: PermissionAccessState, enabled: Bool) -> QuickToggleTile.PermissionVisualState {
        if permission == .denied { return .denied }
        return enabled ? .enabled : .disabled
    }
}
