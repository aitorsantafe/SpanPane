import SwiftUI

/// Marco flotante reutilizable para ventanas del escritorio externo (`S08`, `S09`, `S11`, `S12`).
public struct DesktopWindowFrameView<Content: View>: View {
    private let window: DesktopWindow
    private let isActive: Bool
    private let hitRegistry: DesktopHitRegistry?
    private let onFocus: () -> Void
    private let onMoveOrResize: (CGRect) -> Void
    private let onClose: () -> Void
    private let onMinimize: () -> Void
    private let onMaximize: () -> Void
    private let content: () -> Content

    @State private var dragStartFrame: CGRect?
    @State private var resizeStartFrame: CGRect?

    public init(
        window: DesktopWindow,
        isActive: Bool,
        hitRegistry: DesktopHitRegistry? = nil,
        onFocus: @escaping () -> Void,
        onMoveOrResize: @escaping (CGRect) -> Void,
        onClose: @escaping () -> Void,
        onMinimize: @escaping () -> Void,
        onMaximize: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.window = window
        self.isActive = isActive
        self.hitRegistry = hitRegistry
        self.onFocus = onFocus
        self.onMoveOrResize = onMoveOrResize
        self.onClose = onClose
        self.onMinimize = onMinimize
        self.onMaximize = onMaximize
        self.content = content
    }

    public var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                titleBar
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(DesignTokens.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: window.isMaximized ? 0 : DesignTokens.Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: window.isMaximized ? 0 : DesignTokens.Radius.md)
                    .stroke(
                        isActive ? DesignTokens.Colors.borderInput : DesignTokens.Colors.border,
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
            .shadow(
                color: .black.opacity(isActive ? 0.5 : 0.25),
                radius: isActive ? 22 : 8,
                y: isActive ? 12 : 4
            )

            if !window.isMaximized {
                resizeHandle
            }
        }
        .frame(width: window.frame.width, height: window.frame.height)
        .position(x: window.frame.midX, y: window.frame.midY)
        .onTapGesture {
            onFocus()
        }
    }

    private var titleBar: some View {
        HStack(spacing: DesignTokens.Space.sm) {
            WindowTrafficLights(
                isActive: isActive,
                hitRegistry: hitRegistry,
                windowID: window.id,
                zIndex: Double(window.zIndex) * 10 + 5,
                onClose: onClose,
                onMinimize: onMinimize,
                onMaximize: onMaximize
            )

            Spacer()

            Text(window.title)
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(isActive ? DesignTokens.Colors.text : DesignTokens.Colors.textMuted)
                .lineLimit(1)

            Spacer()
        }
        .padding(.horizontal, DesignTokens.Space.sm)
        .frame(height: DesignTokens.Layout.windowTitlebarHeight)
        .background(DesignTokens.Colors.surfaceElevated)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    onFocus()
                    let base = dragStartFrame ?? window.frame
                    if dragStartFrame == nil {
                        dragStartFrame = base
                    }
                    let moved = CGRect(
                        x: base.origin.x + value.translation.width,
                        y: base.origin.y + value.translation.height,
                        width: base.width,
                        height: base.height
                    )
                    onMoveOrResize(moved)
                }
                .onEnded { _ in
                    dragStartFrame = nil
                }
        )
        .onTapGesture(count: 2) {
            onMaximize()
        }
    }

    private var resizeHandle: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(DesignTokens.Colors.textMuted)
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        onFocus()
                        let base = resizeStartFrame ?? window.frame
                        if resizeStartFrame == nil {
                            resizeStartFrame = base
                        }
                        let resized = CGRect(
                            x: base.origin.x,
                            y: base.origin.y,
                            width: base.width + value.translation.width,
                            height: base.height + value.translation.height
                        )
                        onMoveOrResize(resized)
                    }
                    .onEnded { _ in
                        resizeStartFrame = nil
                    }
            )
            .accessibilityLabel("Redimensionar ventana")
    }
}
