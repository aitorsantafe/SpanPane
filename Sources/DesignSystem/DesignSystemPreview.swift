import SwiftUI

/// Catálogo aislado de primitivas para validar el Design System (equivalente a `/design` en SwiftUI).
public struct DesignSystemPreview: View {
    @State private var selectedTab: CompanionTab = .home
    @State private var isLoading = false

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Space.lg) {
                Text("Design System Primitives")
                    .font(DesignTokens.Typography.xl)
                    .foregroundStyle(DesignTokens.Colors.text)

                StatusCard(
                    title: "Pantalla externa",
                    systemImage: "display",
                    status: .connected("Conectada • 1920×1080"),
                    onSettingsTap: {}
                )

                StatusCard(
                    title: "Ratón Bluetooth",
                    systemImage: "computermouse",
                    status: .disconnected("Sin periférico"),
                    onSettingsTap: {}
                )

                HStack(spacing: DesignTokens.Space.sm) {
                    QuickToggleTile(title: "Mic", systemImage: "mic.fill", state: .enabled) {}
                    QuickToggleTile(title: "Cámara", systemImage: "video.fill", state: .disabled) {}
                    QuickToggleTile(title: "AdBlock", systemImage: "shield.fill", state: .denied) {}
                }

                PrimaryCTA("Entrar al modo Trackpad", systemImage: "computermouse.fill", isLoading: isLoading) {
                    isLoading.toggle()
                }
                PrimaryCTA("Acción secundaria", variant: .secondary, size: .md) {}
                PrimaryCTA("Eliminar ventana", variant: .danger, size: .sm) {}

                HStack {
                    WindowTrafficLights(isActive: true, onClose: {}, onMinimize: {}, onMaximize: {})
                    Spacer()
                    VirtualCursorView(style: .classicArrow, scale: 1.0)
                    VirtualCursorView(style: .minimalDot, scale: 1.0)
                    VirtualCursorView(style: .highContrast, scale: 1.0)
                }
                .padding(DesignTokens.Space.md)
                .background(DesignTokens.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))

                FloatingPillTabBar(selection: $selectedTab)
                    .frame(maxWidth: .infinity)
            }
            .padding(DesignTokens.Space.md)
            .frame(maxWidth: DesignTokens.Layout.companionMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
    }
}

#Preview {
    DesignSystemPreview()
}
