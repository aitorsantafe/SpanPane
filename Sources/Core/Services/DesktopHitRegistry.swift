import CoreGraphics
import Foundation
import Observation
import SwiftUI

/// Estado aislado del cursor para moverlo a 120 Hz sin invalidar las ventanas ni los WKWebView del escritorio.
@Observable
@MainActor
public final class CursorState {
    public var position = CGPoint(x: 420, y: 260)
    public var isVisible = true

    public init(position: CGPoint = CGPoint(x: 420, y: 260), isVisible: Bool = true) {
        self.position = position
        self.isVisible = isVisible
    }
}

/// Registro ligero de botones y controles SwiftUI en coordenadas `"DesktopCanvas"` para clics por trackpad/ratón.
@MainActor
public final class DesktopHitRegistry {
    public struct Target {
        public let id: String
        public var frame: CGRect
        public var zIndex: Double
        public var action: @MainActor () -> Void
    }

    private var targets: [String: Target] = [:]

    public init() {}

    public func register(id: String, frame: CGRect, zIndex: Double, action: @escaping @MainActor () -> Void) {
        guard frame.width > 1, frame.height > 1 else {
            targets.removeValue(forKey: id)
            return
        }
        targets[id] = Target(id: id, frame: frame, zIndex: zIndex, action: action)
    }

    public func unregister(id: String) {
        targets.removeValue(forKey: id)
    }

    public func hitTest(_ point: CGPoint) -> (@MainActor () -> Void)? {
        targets.values
            .filter { $0.frame.contains(point) }
            .sorted { $0.zIndex < $1.zIndex }
            .last?
            .action
    }
}

private struct DesktopClickTargetModifier: ViewModifier {
    let id: String
    let zIndex: Double
    let registry: DesktopHitRegistry
    let action: @MainActor () -> Void

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear {
                            registry.register(
                                id: id,
                                frame: proxy.frame(in: .named("DesktopCanvas")),
                                zIndex: zIndex,
                                action: action
                            )
                        }
                        .onChange(of: proxy.frame(in: .named("DesktopCanvas"))) { _, newFrame in
                            registry.register(id: id, frame: newFrame, zIndex: zIndex, action: action)
                        }
                        .onDisappear {
                            registry.unregister(id: id)
                        }
                }
            )
    }
}

public extension View {
    func desktopClickTarget(
        id: String,
        zIndex: Double = 100,
        registry: DesktopHitRegistry,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        modifier(DesktopClickTargetModifier(id: id, zIndex: zIndex, registry: registry, action: action))
    }
}
