import SwiftUI
import UIKit

/// S03 — Convierte el iPhone en trackpad táctil y teclado virtual para controlar el escritorio externo.
public struct TrackpadModeView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var showVirtualKeyboard = false
    @State private var showLivePreview = true
    @State private var virtualTextBuffer = ""
    @State private var tapPulseID = UUID()
    @State private var tapLabel: String?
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

            if showLivePreview {
                liveDesktopPreview
            }

            if showVirtualKeyboard || coordinator.peripheralConfig.imeBarEnabled {
                virtualKeyboardInputBar
            }

            TrackpadGesturePad(
                oledDark: coordinator.peripheralConfig.oledDarkTrackpad,
                tapToClick: coordinator.peripheralConfig.tapToClick,
                onMove: { coordinator.moveCursor(by: $0) },
                onClick: { button in
                    coordinator.dispatchClick(button: button)
                    tapLabel = coordinator.lastClickDiagnostic ?? (button == .right ? "Clic derecho" : "Clic izquierdo")
                    tapPulseID = UUID()
                },
                onScroll: { coordinator.dispatchScroll(delta: $0) },
                onThreeFingerSwipeUp: { closeTrackpad() }
            )
            .overlay(alignment: .topTrailing) {
                if let badge = coordinator.lastClickDiagnostic ?? tapLabel {
                    Text(badge)
                        .id(tapPulseID)
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.onAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(DesignTokens.Colors.accent.opacity(0.9))
                        .clipShape(Capsule())
                        .padding(DesignTokens.Space.sm)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottom) {
                Text("1 dedo: mover y clic • 2 dedos: desplazamiento / clic dcho. • 3 dedos arriba: salir")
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
            showLivePreview = true
            if coordinator.isPhysicalMouseConnected && !coordinator.userDisabledPointerLock {
                coordinator.isPointerLockRequested = true
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            if !coordinator.externalDisplay.isConnected {
                coordinator.isPointerLockRequested = false
            }
        }
    }

    private func closeTrackpad() {
        if !coordinator.externalDisplay.isConnected {
            coordinator.isPointerLockRequested = false
        }
        if coordinator.activeSheet == .trackpadMode {
            coordinator.activeSheet = nil
        }
        dismiss()
    }

    private var liveDesktopPreview: some View {
        VStack(spacing: 4) {
            InteractiveDesktopMirrorView(coordinator: coordinator)
                .frame(height: 210)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                        .stroke(DesignTokens.Colors.border, lineWidth: 1)
                )
            Text("Espejo interactivo 1:1 — toca o pulsa con el ratón aquí arriba para hacer clic directo en ese punto del monitor")
                .font(.system(size: 10))
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .lineLimit(1)
        }
    }

    private var topUtilityBar: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            Button {
                closeTrackpad()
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
                showLivePreview.toggle()
            } label: {
                Image(systemName: showLivePreview ? "rectangle.inset.filled" : "rectangle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(showLivePreview ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text)
                    .frame(width: 38, height: 38)
                    .background(showLivePreview ? DesignTokens.Colors.accent : DesignTokens.Colors.surface)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Mostrar u ocultar vista del escritorio")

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
                tapLabel = "Clic derecho"
                tapPulseID = UUID()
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

            Button {
                coordinator.dispatchClick(button: .left)
                tapLabel = "Clic izquierdo"
                tapPulseID = UUID()
            } label: {
                Image(systemName: "cursorarrow.click")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .frame(width: 40, height: 40)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }
            .accessibilityLabel("Clic izquierdo")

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

// MARK: - UIKit Multi-Touch Trackpad Surface (Deterministic Touch Tracking)

private struct TrackpadGesturePad: UIViewRepresentable {
    let oledDark: Bool
    let tapToClick: Bool
    let onMove: (CGVector) -> Void
    let onClick: (PointerButton) -> Void
    let onScroll: (CGVector) -> Void
    let onThreeFingerSwipeUp: () -> Void

    func makeUIView(context: Context) -> TrackpadSurfaceUIView {
        let view = TrackpadSurfaceUIView()
        view.layer.cornerRadius = DesignTokens.Radius.xl
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor(DesignTokens.Colors.border).cgColor
        view.isMultipleTouchEnabled = true
        view.isExclusiveTouch = false

        let swipeUpThree = UISwipeGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleThreeFingerSwipeUp)
        )
        swipeUpThree.direction = .up
        swipeUpThree.numberOfTouchesRequired = 3
        swipeUpThree.cancelsTouchesInView = false
        view.addGestureRecognizer(swipeUpThree)

        view.onSingleFingerMove = { delta in context.coordinator.parent.onMove(delta) }
        view.onTwoFingerScroll = { delta in context.coordinator.parent.onScroll(delta) }
        view.onTap = { button in context.coordinator.parent.onClick(button) }
        return view
    }

    func updateUIView(_ uiView: TrackpadSurfaceUIView, context: Context) {
        uiView.backgroundColor = oledDark
            ? UIColor(DesignTokens.Colors.trackpadOledBg)
            : UIColor(DesignTokens.Colors.surface)
        uiView.tapToClick = tapToClick
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: TrackpadGesturePad

        init(parent: TrackpadGesturePad) {
            self.parent = parent
        }

        @objc func handleThreeFingerSwipeUp() {
            parent.onThreeFingerSwipeUp()
        }
    }
}

/// Superficie táctil UIKit con seguimiento directo de toques para evitar cancelación de tap cuando el teclado virtual está activo.
@MainActor
private final class TrackpadSurfaceUIView: UIView {
    var tapToClick = true
    var onSingleFingerMove: ((CGVector) -> Void)?
    var onTwoFingerScroll: ((CGVector) -> Void)?
    var onTap: ((PointerButton) -> Void)?

    private var activeTouches: [UITouch: CGPoint] = [:]
    private var initialPoints: [UITouch: CGPoint] = [:]
    private var gestureStartTime: Date?
    private var peakTouchCount = 0
    private var totalTravel: CGFloat = 0
    private var isDraggingCursor = false
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if activeTouches.isEmpty {
            gestureStartTime = Date()
            peakTouchCount = 0
            totalTravel = 0
            isDraggingCursor = false
            haptic.prepare()
        }
        for touch in touches {
            let loc = touch.location(in: self)
            activeTouches[touch] = loc
            initialPoints[touch] = loc
        }
        peakTouchCount = max(peakTouchCount, activeTouches.count)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesMoved(touches, with: event)
        let currentCount = activeTouches.count

        if currentCount == 1, let touch = activeTouches.keys.first {
            let previous = activeTouches[touch] ?? touch.location(in: self)
            let current = touch.location(in: self)
            let dx = current.x - previous.x
            let dy = current.y - previous.y
            activeTouches[touch] = current

            let start = initialPoints[touch] ?? current
            let distFromStart = hypot(current.x - start.x, current.y - start.y)
            totalTravel = max(totalTravel, distFromStart)

            // Pequeño umbral (4 pt) para que un toque con teclado abierto no se confunda con arrastre.
            if distFromStart >= 4 || isDraggingCursor {
                isDraggingCursor = true
                onSingleFingerMove?(CGVector(dx: dx, dy: dy))
            }
        } else if currentCount == 2 {
            var sumDx: CGFloat = 0
            var sumDy: CGFloat = 0
            for touch in activeTouches.keys {
                let previous = activeTouches[touch] ?? touch.location(in: self)
                let current = touch.location(in: self)
                sumDx += (current.x - previous.x)
                sumDy += (current.y - previous.y)
                activeTouches[touch] = current
                let start = initialPoints[touch] ?? current
                totalTravel = max(totalTravel, hypot(current.x - start.x, current.y - start.y))
            }
            let avgDelta = CGVector(dx: sumDx / 2.0, dy: sumDy / 2.0)
            if totalTravel >= 5 {
                onTwoFingerScroll?(avgDelta)
            }
        } else {
            for touch in touches {
                activeTouches[touch] = touch.location(in: self)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        for touch in touches {
            let current = touch.location(in: self)
            if let start = initialPoints[touch] {
                totalTravel = max(totalTravel, hypot(current.x - start.x, current.y - start.y))
            }
            activeTouches.removeValue(forKey: touch)
            initialPoints.removeValue(forKey: touch)
        }

        if activeTouches.isEmpty {
            let elapsed = Date().timeIntervalSince(gestureStartTime ?? Date())
            if elapsed < 0.70 {
                if peakTouchCount == 1 && tapToClick && totalTravel < 22 {
                    haptic.impactOccurred()
                    onTap?(.left)
                } else if peakTouchCount == 2 && totalTravel < 26 {
                    haptic.impactOccurred()
                    onTap?(.right)
                }
            }
            resetState()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        for touch in touches {
            activeTouches.removeValue(forKey: touch)
            initialPoints.removeValue(forKey: touch)
        }
        if activeTouches.isEmpty {
            resetState()
        }
    }

    private func resetState() {
        gestureStartTime = nil
        peakTouchCount = 0
        totalTravel = 0
        isDraggingCursor = false
    }
}

// MARK: - Interactive 1:1 Remote Mirror Canvas (Finger & AssistiveTouch Mouse)

public struct InteractiveDesktopMirrorView: View {
    @Bindable var coordinator: DesktopCoordinator

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let extSize = coordinator.effectiveExternalState.resolution
        let safeW = max(1, extSize.width)
        let safeH = max(1, extSize.height)

        GeometryReader { geo in
            let scale = min(geo.size.width / safeW, geo.size.height / safeH)
            let fitW = safeW * scale
            let fitH = safeH * scale

            ZStack {
                ExternalDesktopView(coordinator: coordinator, isInteractiveCanvas: false)
                    .frame(width: safeW, height: safeH)
                    .scaleEffect(scale, anchor: .center)
                    .frame(width: fitW, height: fitH)
                    .clipped()

                RemoteMirrorInputSurface(
                    targetResolution: CGSize(width: safeW, height: safeH),
                    onHoverMove: { point in
                        coordinator.moveCursorAbsolute(to: point)
                    },
                    onTapAt: { point, button in
                        coordinator.moveCursorAbsolute(to: point)
                        coordinator.dispatchClick(button: button)
                    },
                    onDragTo: { point in
                        coordinator.moveCursorAbsolute(to: point)
                    }
                )
                .frame(width: fitW, height: fitH)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(DesignTokens.Colors.bg)
    }
}

private struct RemoteMirrorInputSurface: UIViewRepresentable {
    let targetResolution: CGSize
    let onHoverMove: (CGPoint) -> Void
    let onTapAt: (CGPoint, PointerButton) -> Void
    let onDragTo: (CGPoint) -> Void

    func makeUIView(context: Context) -> RemoteMirrorSurfaceUIView {
        let view = RemoteMirrorSurfaceUIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        view.targetResolution = targetResolution
        view.onHoverMove = { context.coordinator.parent.onHoverMove($0) }
        view.onTapAt = { pt, btn in context.coordinator.parent.onTapAt(pt, btn) }
        view.onDragTo = { context.coordinator.parent.onDragTo($0) }
        return view
    }

    func updateUIView(_ uiView: RemoteMirrorSurfaceUIView, context: Context) {
        uiView.targetResolution = targetResolution
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator {
        var parent: RemoteMirrorInputSurface
        init(parent: RemoteMirrorInputSurface) {
            self.parent = parent
        }
    }
}

@MainActor
private final class RemoteMirrorSurfaceUIView: UIView {
    var targetResolution = CGSize(width: 1280, height: 720)
    var onHoverMove: ((CGPoint) -> Void)?
    var onTapAt: ((CGPoint, PointerButton) -> Void)?
    var onDragTo: ((CGPoint) -> Void)?

    private var activeTouches: Set<UITouch> = []
    private var startPoint: CGPoint?
    private var lastPoint: CGPoint?
    private var gestureStartTime: Date?
    private var peakTouchCount = 0
    private var maxTravel: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHover(_:)))
        hover.allowedTouchTypes = [
            NSNumber(value: UITouch.TouchType.direct.rawValue),
            NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)
        ]
        hover.cancelsTouchesInView = false
        addGestureRecognizer(hover)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func handleHover(_ recognizer: UIHoverGestureRecognizer) {
        if recognizer.state == .began || recognizer.state == .changed {
            onHoverMove?(mapToDesktop(recognizer.location(in: self)))
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if activeTouches.isEmpty {
            gestureStartTime = Date()
            peakTouchCount = 0
            maxTravel = 0
            startPoint = touches.first?.location(in: self)
        }
        for touch in touches {
            activeTouches.insert(touch)
            lastPoint = touch.location(in: self)
        }
        peakTouchCount = max(peakTouchCount, activeTouches.count)
        if peakTouchCount == 1, let p = lastPoint {
            onDragTo?(mapToDesktop(p))
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesMoved(touches, with: event)
        guard let touch = touches.first else { return }
        let loc = touch.location(in: self)
        lastPoint = loc
        if let startPoint {
            maxTravel = max(maxTravel, hypot(loc.x - startPoint.x, loc.y - startPoint.y))
        }
        if activeTouches.count == 1 {
            onDragTo?(mapToDesktop(loc))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        for touch in touches {
            let loc = touch.location(in: self)
            lastPoint = loc
            if let startPoint {
                maxTravel = max(maxTravel, hypot(loc.x - startPoint.x, loc.y - startPoint.y))
            }
            activeTouches.remove(touch)
        }

        if activeTouches.isEmpty {
            let elapsed = Date().timeIntervalSince(gestureStartTime ?? Date())
            if elapsed < 0.70, let loc = lastPoint {
                let target = mapToDesktop(loc)
                if peakTouchCount == 1 && maxTravel < 22 {
                    onTapAt?(target, .left)
                } else if peakTouchCount == 2 && maxTravel < 26 {
                    onTapAt?(target, .right)
                }
            }
            gestureStartTime = nil
            peakTouchCount = 0
            maxTravel = 0
            startPoint = nil
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        for touch in touches {
            activeTouches.remove(touch)
        }
        if activeTouches.isEmpty {
            gestureStartTime = nil
            peakTouchCount = 0
            maxTravel = 0
            startPoint = nil
        }
    }

    private func mapToDesktop(_ point: CGPoint) -> CGPoint {
        let w = max(1, bounds.width)
        let h = max(1, bounds.height)
        let nx = min(max(point.x / w, 0), 1)
        let ny = min(max(point.y / h, 0), 1)
        return CGPoint(x: nx * targetResolution.width, y: ny * targetResolution.height)
    }
}
