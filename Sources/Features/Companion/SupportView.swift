import SwiftUI
import UIKit

/// S05 — Diagnóstico de hardware/periféricos, preguntas frecuentes y soporte por correo.
public struct SupportView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.openURL) private var openURL

    @State private var copiedDiagnostics = false

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Space.md) {
                Text("Soporte y diagnóstico")
                    .font(DesignTokens.Typography.xl)
                    .foregroundStyle(DesignTokens.Colors.text)

                diagnosticCard

                PrimaryCTA("Enviar correo a soporte", systemImage: "envelope.fill") {
                    sendSupportEmail()
                }

                PrimaryCTA(
                    copiedDiagnostics ? "Diagnóstico copiado al portapapeles" : "Copiar diagnóstico técnico",
                    systemImage: "doc.on.doc",
                    variant: .secondary,
                    size: .md
                ) {
                    UIPasteboard.general.string = diagnosticSummary
                    copiedDiagnostics = true
                }

                faqSection
            }
            .padding(.horizontal, DesignTokens.Space.md)
            .padding(.top, DesignTokens.Space.md)
            .padding(.bottom, 100)
            .frame(maxWidth: DesignTokens.Layout.companionMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
    }

    private var diagnosticCard: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.xs) {
            Text("Estado actual del dispositivo")
                .font(DesignTokens.Typography.baseSemibold)
                .foregroundStyle(DesignTokens.Colors.text)

            Text(diagnosticSummary)
                .font(DesignTokens.Typography.monoSm)
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(DesignTokens.Space.md)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }

    private var faqSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
            Text("Preguntas frecuentes")
                .font(DesignTokens.Typography.lg)
                .foregroundStyle(DesignTokens.Colors.text)

            faqItem(
                question: "La pantalla externa muestra bordes negros o no aparece",
                answer: "Comprueba que el cable USB-C soporte salida de vídeo (DisplayPort Alt Mode) o utiliza un adaptador HDMI oficial. Si tu iPhone no admite vídeo por cable, usa AirPlay."
            )
            faqItem(
                question: "Un botón dentro de una web no responde al clic del trackpad",
                answer: "Algunos iframes externos restringen clics sintéticos por seguridad. Pulsa 'Vista móvil' en la barra del trackpad para completar esa acción directamente en el iPhone y vuelve al monitor."
            )
        }
    }

    private func faqItem(question: String, answer: String) -> some View {
        DisclosureGroup {
            Text(answer)
                .font(DesignTokens.Typography.sm)
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .padding(.top, DesignTokens.Space.xs)
        } label: {
            Text(question)
                .font(DesignTokens.Typography.smMedium)
                .foregroundStyle(DesignTokens.Colors.text)
                .multilineTextAlignment(.leading)
        }
        .padding(DesignTokens.Space.md)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }

    private var diagnosticSummary: String {
        let screenStatus: String
        switch coordinator.effectiveExternalState {
        case .connected(let name, let res, let fps):
            screenStatus = "Conectada (\(name), \(Int(res.width))x\(Int(res.height)) @ \(fps)Hz)"
        case .disconnected:
            screenStatus = "Desconectada"
        }

        return """
        Modelo: \(UIDevice.current.model)
        iOS: \(UIDevice.current.systemVersion)
        Pantalla externa: \(screenStatus)
        Detección UIKit: \(coordinator.displayDiagnosticsDetail)
        Teclado físico: \(coordinator.isPhysicalKeyboardConnected ? "Sí" : "No")
        Ratón físico: \(coordinator.isPhysicalMouseConnected ? "Sí" : "No") (Captura: \(coordinator.isPointerLockedBySystem ? "Activa" : (coordinator.isPointerLockRequested ? "Solicitada" : "Inactiva")) | Movs: \(coordinator.mouseMoveEventCount) | Clics: \(coordinator.mouseButtonEventCount))
        Ventanas abiertas: \(coordinator.windows.count)
        """
    }

    private func sendSupportEmail() {
        let body = diagnosticSummary.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let mailto = URL(string: "mailto:support@spanpane.example?subject=Soporte%20SpanPane&body=\(body)") {
            openURL(mailto)
        }
    }
}
