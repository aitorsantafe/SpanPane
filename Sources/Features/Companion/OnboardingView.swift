import SwiftUI

/// S01 — Asistente de configuración en 4 pasos + catálogo completo de funciones + guía AssistiveTouch.
public struct OnboardingView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var stepIndex = 0
    @State private var showFullCatalog = false

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    private var totalSteps: Int {
        coordinator.peripheralConfig.preferredInputMode == .physicalMouse ? 4 : 3
    }

    public var body: some View {
        VStack(spacing: DesignTokens.Space.md) {
            topBar

            TabView(selection: $stepIndex) {
                step1Overview.tag(0)
                step2InputSelection.tag(1)
                step3DisplayCompatibility.tag(2)
                if totalSteps == 4 {
                    step4MouseAssistiveTouchGuide.tag(3)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            bottomCTA
        }
        .padding(DesignTokens.Space.md)
        .frame(maxWidth: DesignTokens.Layout.companionMaxWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .sheet(isPresented: $showFullCatalog) {
            FeatureCatalogSheet()
        }
    }

    private var topBar: some View {
        HStack {
            if stepIndex > 0 {
                Button {
                    withAnimation { stepIndex -= 1 }
                } label: {
                    Label("Atrás", systemImage: "chevron.left")
                        .font(DesignTokens.Typography.smMedium)
                        .foregroundStyle(DesignTokens.Colors.text)
                }
            } else {
                Spacer().frame(width: 56)
            }

            Spacer()

            HStack(spacing: 8) {
                ForEach(0..<totalSteps, id: \.self) { idx in
                    Circle()
                        .fill(idx == stepIndex ? DesignTokens.Colors.accent : DesignTokens.Colors.border)
                        .frame(width: 8, height: 8)
                }
            }

            Spacer()

            Button("Omitir") {
                Task {
                    await coordinator.completeOnboarding()
                    dismiss()
                }
            }
            .font(DesignTokens.Typography.smMedium)
            .foregroundStyle(DesignTokens.Colors.textMuted)
        }
    }

    // MARK: - Step 1: Value Prop + "Y mucho más"

    private var step1Overview: some View {
        ScrollView {
            VStack(spacing: DesignTokens.Space.md) {
                Text("SpanPane")
                    .font(DesignTokens.Typography.display)
                    .foregroundStyle(DesignTokens.Colors.accent)

                Text("Tu pantalla grande, desde tu bolsillo")
                    .font(DesignTokens.Typography.baseSemibold)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .multilineTextAlignment(.center)

                highlightRow(
                    icon: "macwindow.on.rectangle",
                    tint: DesignTokens.Colors.accent,
                    title: "Escritorio completo en monitor o TV",
                    subtitle: "Sin barras negras. Convierte cualquier web en app."
                )
                highlightRow(
                    icon: "play.rectangle.fill",
                    tint: DesignTokens.Colors.danger,
                    title: "Vídeo y juegos a pantalla completa",
                    subtitle: "Bloqueador integrado y soporte de mando Bluetooth."
                )
                highlightRow(
                    icon: "doc.richtext.fill",
                    tint: DesignTokens.Colors.accent,
                    title: "Documentos Office, PDF y videollamadas",
                    subtitle: "Previsualiza archivos, firma PDFs y únete con cámara/mic."
                )
                highlightRow(
                    icon: "folder.fill",
                    tint: DesignTokens.Colors.warning,
                    title: "Gestor de archivos y descargas reales",
                    subtitle: "Carpetas locales, ZIP, iCloud y acceso directo."
                )
                highlightRow(
                    icon: "keyboard",
                    tint: DesignTokens.Colors.success,
                    title: "Ratón, teclado y atajos o trackpad iPhone",
                    subtitle: "Elige periféricos físicos o usa la pantalla táctil."
                )

                Button {
                    showFullCatalog = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("Y mucho más")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .padding(.vertical, 6)
                }

                HStack(spacing: DesignTokens.Space.sm) {
                    Image(systemName: "wand.and.stars")
                        .foregroundStyle(DesignTokens.Colors.accent)
                    Text("Realizaremos una configuración rápida para comenzar.")
                        .font(DesignTokens.Typography.sm)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
                .padding(DesignTokens.Space.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DesignTokens.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
            }
            .padding(.vertical, DesignTokens.Space.sm)
        }
    }

    private func highlightRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: DesignTokens.Space.sm) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(DesignTokens.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)
                Text(subtitle)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            }
            Spacer()
        }
        .padding(DesignTokens.Space.sm)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }

    // MARK: - Step 2: Physical Mouse vs iPhone Trackpad

    private var step2InputSelection: some View {
        VStack(spacing: DesignTokens.Space.md) {
            Spacer()

            Image(systemName: "cursorarrow.and.square.on.square.dashed")
                .font(.system(size: 40))
                .foregroundStyle(DesignTokens.Colors.accent)
                .frame(width: 72, height: 72)
                .background(DesignTokens.Colors.surface)
                .clipShape(Circle())

            Text("Configuremos los dispositivos de entrada")
                .font(DesignTokens.Typography.xl)
                .foregroundStyle(DesignTokens.Colors.text)
                .multilineTextAlignment(.center)

            Text("¿Cómo quieres controlar el cursor en tu pantalla externa?")
                .font(DesignTokens.Typography.sm)
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .multilineTextAlignment(.center)

            inputChoiceCard(
                mode: .physicalMouse,
                icon: "computermouse.fill",
                title: "Un ratón físico",
                subtitle: "Conecta un ratón Bluetooth o USB-C para la máxima precisión."
            )

            inputChoiceCard(
                mode: .iphoneTrackpad,
                icon: "hand.point.up.left.fill",
                title: "La pantalla del iPhone como trackpad",
                subtitle: "Usa la pantalla táctil de tu iPhone o iPad como trackpad y teclado."
            )

            HStack(alignment: .top, spacing: DesignTokens.Space.sm) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(DesignTokens.Colors.warning)
                Text("Siempre puedes alternar entre ambas opciones más tarde desde el panel principal o los ajustes.")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            }
            .padding(DesignTokens.Space.md)
            .background(DesignTokens.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))

            Spacer()
        }
    }

    private func inputChoiceCard(mode: PreferredInputMode, icon: String, title: String, subtitle: String) -> some View {
        let selected = coordinator.peripheralConfig.preferredInputMode == mode
        return Button {
            coordinator.peripheralConfig.preferredInputMode = mode
            coordinator.saveSettings()
        } label: {
            HStack(spacing: DesignTokens.Space.md) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .frame(width: 40, height: 40)
                    .background(DesignTokens.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DesignTokens.Typography.baseSemibold)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Text(subtitle)
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }

                Spacer()

                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? DesignTokens.Colors.accent : DesignTokens.Colors.borderInput)
            }
            .padding(DesignTokens.Space.md)
            .background(selected ? DesignTokens.Colors.surfaceElevated : DesignTokens.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                    .stroke(selected ? DesignTokens.Colors.accent : DesignTokens.Colors.border, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Step 3: Display Compatibility

    private var step3DisplayCompatibility: some View {
        VStack(spacing: DesignTokens.Space.lg) {
            Spacer()
            Image(systemName: "display")
                .font(.system(size: 48))
                .foregroundStyle(DesignTokens.Colors.accent)

            Text("Conecta tu monitor o televisor")
                .font(DesignTokens.Typography.xl)
                .foregroundStyle(DesignTokens.Colors.text)
                .multilineTextAlignment(.center)

            Text(hardwareText)
                .font(DesignTokens.Typography.base)
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .multilineTextAlignment(.center)

            StatusCard(
                title: "Estado de salida de vídeo",
                systemImage: "cable.connector",
                status: coordinator.effectiveExternalState.isConnected
                    ? .connected("Pantalla detectada")
                    : .disconnected("Esperando cable USB-C / HDMI o AirPlay")
            )
            Spacer()
        }
    }

    // MARK: - Step 4: 5-step AssistiveTouch Mouse Guide

    private var step4MouseAssistiveTouchGuide: some View {
        ScrollView {
            VStack(spacing: DesignTokens.Space.sm) {
                Image(systemName: "computermouse.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .frame(width: 60, height: 60)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(Circle())

                Text("Guía de configuración del ratón")
                    .font(DesignTokens.Typography.xl)
                    .foregroundStyle(DesignTokens.Colors.text)

                Text("Para que el ratón controle solo el monitor externo sin activar la pantalla del iPhone, aplica estos ajustes de iOS:")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                    .multilineTextAlignment(.center)

                assistiveStepCard(
                    number: 1,
                    title: "Activar AssistiveTouch",
                    body: "Ajustes > Accesibilidad > Táctil > AssistiveTouch",
                    badge: "Activar",
                    badgeTint: DesignTokens.Colors.success
                )
                assistiveStepCard(
                    number: 2,
                    title: "Desactivar Mostrar menú siempre",
                    body: "AssistiveTouch > Dispositivos de puntero > Mostrar menú siempre",
                    badge: "Desactivar",
                    badgeTint: DesignTokens.Colors.danger
                )
                assistiveStepCard(
                    number: 3,
                    title: "Desactivar gestos táctiles mediante puntero",
                    body: "AssistiveTouch > Realizar gestos táctiles",
                    badge: "Desactivar",
                    badgeTint: DesignTokens.Colors.danger
                )
                assistiveStepCard(
                    number: 4,
                    title: "Establecer sensibilidad de seguimiento en medio",
                    body: "AssistiveTouch > Dispositivos de puntero > Sensibilidad",
                    badge: "Medio",
                    badgeTint: DesignTokens.Colors.accent
                )
                assistiveStepCard(
                    number: 5,
                    title: "Establecer Haptic Touch en lento",
                    body: "Ajustes > Accesibilidad > Táctil > Haptic Touch",
                    badge: "Lento",
                    badgeTint: DesignTokens.Colors.warning
                )
            }
        }
    }

    private func assistiveStepCard(number: Int, title: String, body: String, badge: String, badgeTint: Color) -> some View {
        HStack(alignment: .top, spacing: DesignTokens.Space.sm) {
            Text("\(number)")
                .font(DesignTokens.Typography.smMedium)
                .foregroundStyle(DesignTokens.Colors.onAccent)
                .frame(width: 26, height: 26)
                .background(DesignTokens.Colors.accent)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)
                Text(body)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                Text(badge)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(badgeTint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(badgeTint.opacity(0.15))
                    .clipShape(Capsule())
            }
            Spacer()
        }
        .padding(DesignTokens.Space.md)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }

    private var bottomCTA: some View {
        let isLast = stepIndex >= totalSteps - 1
        let ctaTitle: String
        if stepIndex == 0 {
            ctaTitle = "Empezar"
        } else if stepIndex == 1 && coordinator.peripheralConfig.preferredInputMode == .physicalMouse {
            ctaTitle = "Continuar con ratón físico"
        } else if isLast && totalSteps == 4 {
            ctaTitle = "He aplicado estos ajustes"
        } else if isLast {
            ctaTitle = "Entrar al escritorio"
        } else {
            ctaTitle = "Continuar"
        }

        return PrimaryCTA(ctaTitle, systemImage: isLast ? "checkmark.circle.fill" : "arrow.right") {
            if !isLast {
                withAnimation { stepIndex += 1 }
            } else {
                Task {
                    await coordinator.completeOnboarding()
                    dismiss()
                }
            }
        }
    }

    private var hardwareText: String {
        switch coordinator.hardwareSupport {
        case .supported(let reason), .wirelessOnly(let reason), .unsupported(let reason):
            reason
        }
    }
}

// MARK: - Complete Feature Catalog Modal ("Todo en SpanPane")

private struct FeatureCatalogSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Space.md) {
                    sectionHeader("ESCRITORIO")
                    catalogItem("rectangle.3.group.fill", "Multitarea real", "Arrastra, redimensiona, apila ventanas y crea múltiples escritorios virtuales.")
                    catalogItem("square.grid.2x2.fill", "Cualquier web como app", "Fija tus servicios favoritos en el Dock y en el Cajón de Apps.")
                    catalogItem("magnifyingglass", "Búsqueda instantánea (⌥Space)", "Encuentra apps, archivos, cálculos, conversiones y eventos.")
                    catalogItem("iphone.and.arrow.forward", "Una segunda pantalla", "Usa la pantalla de tu iPhone o iPad como monitor secundario adicional.")
                    catalogItem("rotate.right.fill", "Se adapta a cualquier pantalla", "Rota entre vertical y horizontal y ajusta la escala del escritorio.")

                    sectionHeader("MIRA Y JUEGA")
                    catalogItem("hand.raised.slash.fill", "Bloqueador de anuncios integrado", "Bloqueo global y por sitio mediante reglas nativas de WebKit.")
                    catalogItem("gamecontroller.fill", "Juego en la nube", "Soporte de mandos Bluetooth de borde a borde para streaming y juegos.")
                    catalogItem("photo.on.rectangle.angled", "Fototeca y reproductores", "Visualiza fotos y vídeos locales a pantalla completa.")

                    sectionHeader("TRABAJO")
                    catalogItem("doc.text.magnifyingglass", "Visor de Office y PDF", "Abre documentos Word, Excel, PowerPoint y firma/anota PDFs.")
                    catalogItem("video.fill", "Videollamadas con cámara y mic", "Usa Meet, Zoom o Teams en escritorio con los permisos del teléfono.")
                    catalogItem("calendar", "Calendario y Recordatorios", "Sincronizados directamente con EventKit de tu dispositivo.")
                    catalogItem("note.text", "Notas, Calculadora y widgets", "Herramientas diarias flotantes y widgets en el lienzo del escritorio.")

                    sectionHeader("NAVEGADOR Y PRIVACIDAD")
                    catalogItem("lock.shield.fill", "Privado por diseño", "Sin telemetría ni cuentas externas; credenciales en Keychain.")
                    catalogItem("square.and.arrow.down.fill", "Importación y descargas reales", "Importa marcadores/contraseñas de Safari o Chrome y descomprime ZIPs.")

                    sectionHeader("EN TODAS PARTES")
                    catalogItem("character.bubble.fill", "Entrada IME en pantalla grande", "Soporte de escritura japonesa, china y coreana en la barra del escritorio.")
                    catalogItem("icloud.fill", "Sincronización de iCloud", "Comparte tus ajustes y marcadores entre iPhone y iPad.")
                }
                .padding(DesignTokens.Space.md)
            }
            .background(DesignTokens.Colors.bg.ignoresSafeArea())
            .navigationTitle("Todo en SpanPane")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    .accessibilityLabel("Cerrar catálogo")
                }
            }
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(DesignTokens.Typography.xs)
            .foregroundStyle(DesignTokens.Colors.textMuted)
            .padding(.top, DesignTokens.Space.xs)
    }

    private func catalogItem(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: DesignTokens.Space.sm) {
            Image(systemName: symbol)
                .font(.system(size: 18))
                .foregroundStyle(DesignTokens.Colors.accent)
                .frame(width: 36, height: 36)
                .background(DesignTokens.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DesignTokens.Typography.baseSemibold)
                    .foregroundStyle(DesignTokens.Colors.text)
                Text(detail)
                    .font(DesignTokens.Typography.sm)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            }
            Spacer()
        }
        .padding(DesignTokens.Space.md)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }
}
