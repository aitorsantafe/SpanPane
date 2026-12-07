import SwiftUI
import UIKit

/// S03 — Convierte el iPhone en trackpad táctil y teclado virtual para controlar el escritorio externo.
public struct TrackpadModeView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var showVirtualKeyboard = false
    @State private var virtualTextBuffer = ""
    @FocusState private var isTextFieldFocused: Bool

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        VStack(spacing: DesignTokens.Space.sm) {
            topUtilityBar

            if !coordinator.effectiveExternalState.isConnected {
                disconnectedBanner
            }

            if showVirtualKeyboard || coordinator.peripheralConfig.imeBarEnabled {
                virtualKeyboardInputBar
            }

            TrackpadGesturePad(
                oledDark: coordinator.peripheralConfig.oledDarkTrackpad,
                tapToClick: coordinator.peripheralConfig.tapToClick,
                onMove: { coordinator.moveCursor(by: $0) },
                onClick: { coordinator.dispatchClick(button: $0) },
                onScroll: { coordinator.dispatchScroll(delta: $0) },
                onThreeFingerSwipeUp: { dismiss() }
            )
            .overlay(alignment: .bottom) {
                Text("1 dedo: mover y clic • 2 dedos: desplazamiento • 3 dedos arriba: salir")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DesignTokens.Space.md)
                    .padding(.bottom, DesignTokens.Space.lg)
                    .allowsHitTesting(false)
            }
        }
        .padding(DesignTokens.Space.sm)
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private var topUtilityBar: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            Button {
                dismiss()
            } label: {
                Label("Salir", systemImage: "chevron.down")
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(Capsule())
            }

            Spacer()

            Button {
                showVirtualKeyboard.toggle()
                isTextFieldFocused = showVirtualKeyboard
            } label: {
                Image(systemName: showVirtualKeyboard ? "keyboard.chevron.compact.down" : "keyboard")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(showVirtualKeyboard ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text)
                    .frame(width: 44, height: 38)
                    .background(showVirtualKeyboard ? DesignTokens.Colors.accent : DesignTokens.Colors.surface)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Alternar teclado virtual")

            Button {
                coordinator.openMobileFallbackForActiveTab()
            } label: {
                Label("Vista móvil", systemImage: "iphone")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Cambiar temporalmente la pestaña activa al iPhone")

            Button {
                coordinator.toggleSmartSearch()
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .frame(width: 38, height: 38)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Búsqueda instantánea")

            Button {
                coordinator.dispatchClick(button: .right)
            } label: {
                Text("Clic dcho.")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(Capsule())
            }
        }
    }

    private var virtualKeyboardInputBar: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            TextField("Escribe aquí para enviar al navegador externo...", text: $virtualTextBuffer)
                .font(DesignTokens.Typography.sm)
                .foregroundStyle(DesignTokens.Colors.text)
                .focused($isTextFieldFocused)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(DesignTokens.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                        .stroke(DesignTokens.Colors.borderInput, lineWidth: 1)
                )
                .onSubmit {
                    flushText()
                }

            PrimaryCTA("Enviar", size: .sm, fullWidth: false) {
                flushText()
            }
        }
    }

    private var disconnectedBanner: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(DesignTokens.Colors.warning)
            Text("No hay monitor externo conectado. Activa la vista previa en Inicio o conecta un cable.")
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.text)
            Spacer()
        }
        .padding(DesignTokens.Space.sm)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
    }

    private func flushText() {
        guard !virtualTextBuffer.isEmpty else { return }
        coordinator.sendVirtualText(virtualTextBuffer)
        virtualTextBuffer = ""
    }
}

// MARK: - UIKit Multi-Touch Trackpad Surface

private struct TrackpadGesturePad: UIViewRepresentable {
    let oledDark: Bool
    let tapToClick: Bool
    let onMove: (CGVector) -> Void
    let onClick: (PointerButton) -> Void
    let onScroll: (CGVector) -> Void
    let onThreeFingerSwipeUp: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.layer.cornerRadius = DesignTokens.Radius.xl
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor(DesignTokens.Colors.border).cgColor

        let panOne = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleOneFingerPan(_:)))
        panOne.minimumNumberOfTouches = 1
        panOne.maximumNumberOfTouches = 1
        view.addGestureRecognizer(panOne)

        let panTwo = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTwoFingerScroll(_:)))
        panTwo.minimumNumberOfTouches = 2
        panTwo.maximumNumberOfTouches = 2
        view.addGestureRecognizer(panTwo)

        let tapOne = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
        tapOne.numberOfTouchesRequired = 1
        view.addGestureRecognizer(tapOne)

        let tapTwo = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTwoFingerTap(_:)))
        tapTwo.numberOfTouchesRequired = 2
        view.addGestureRecognizer(tapTwo)

        let swipeUpThree = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleThreeFingerSwipeUp))
        swipeUpThree.direction = .up
        swipeUpThree.numberOfTouchesRequired = 3
        view.addGestureRecognizer(swipeUpThree)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        uiView.backgroundColor = oledDark
            ? UIColor(DesignTokens.Colors.trackpadOledBg)
            : UIColor(DesignTokens.Colors.surface)
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: TrackpadGesturePad
        private var previousTranslation: CGPoint = .zero
        private var previousScrollTranslation: CGPoint = .zero

        init(parent: TrackpadGesturePad) {
            self.parent = parent
        }

        @objc func handleOneFingerPan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)
            switch gesture.state {
            case .began:
                previousTranslation = .zero
            case .changed:
                let dx = translation.x - previousTranslation.x
                let dy = translation.y - previousTranslation.y
                previousTranslation = translation
                parent.onMove(CGVector(dx: dx, dy: dy))
            default:
                previousTranslation = .zero
            }
        }

        @objc func handleTwoFingerScroll(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)
            switch gesture.state {
            case .began:
                previousScrollTranslation = .zero
            case .changed:
                let dx = translation.x - previousScrollTranslation.x
                let dy = translation.y - previousScrollTranslation.y
                previousScrollTranslation = translation
                parent.onScroll(CGVector(dx: dx, dy: dy))
            default:
                previousScrollTranslation = .zero
            }
        }

        @objc func handleSingleTap(_ gesture: UITapGestureRecognizer) {
            guard parent.tapToClick, gesture.state == .ended else { return }
            parent.onClick(.left)
        }

        @objc func handleTwoFingerTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended else { return }
            parent.onClick(.right)
        }

        @objc func handleThreeFingerSwipeUp() {
            parent.onThreeFingerSwipeUp()
        }
    }
}
