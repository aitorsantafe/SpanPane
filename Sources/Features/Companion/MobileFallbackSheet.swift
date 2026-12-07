import SwiftUI

/// S07 — Muestra temporalmente el `WKWebView` vivo en la pantalla del iPhone
/// para completar acciones en iframes cross-origin o teclados IME sin recargar la página.
public struct MobileFallbackSheet: View {
    @Bindable var coordinator: DesktopCoordinator
    let tabID: UUID
    @Environment(\.dismiss) private var dismiss

    public init(coordinator: DesktopCoordinator, tabID: UUID) {
        self.coordinator = coordinator
        self.tabID = tabID
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vista móvil temporal")
                        .font(DesignTokens.Typography.baseSemibold)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Text("Completa aquí la interacción y vuelve al monitor sin perder la sesión.")
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
                Spacer()
                PrimaryCTA("Volver al monitor", size: .sm, fullWidth: false) {
                    coordinator.returnFromMobileFallback()
                    dismiss()
                }
            }
            .padding(DesignTokens.Space.sm)
            .background(DesignTokens.Colors.surface)

            if let tab = coordinator.tabs.first(where: { $0.id == tabID }) {
                ReparentableWebView(tab: tab, windowFrame: .zero, coordinator: coordinator)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("Pestaña no disponible", systemImage: "exclamationmark.triangle")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DesignTokens.Colors.bg)
            }
        }
        .onDisappear {
            coordinator.returnFromMobileFallback()
        }
    }
}
