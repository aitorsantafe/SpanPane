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
    public var clickPulseID: UUID?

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
    private var webFrames: [UUID: CGRect] = [:]

    public init() {}

    public func setWebFrame(_ frame: CGRect, for windowID: UUID) {
        guard frame.width > 1, frame.height > 1 else {
            webFrames.removeValue(forKey: windowID)
            return
        }
        webFrames[windowID] = frame
    }

    public func webFrame(for windowID: UUID) -> CGRect? {
        webFrames[windowID]
    }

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
        hitTestWithID(point)?.action
    }

    public func hitTestWithID(_ point: CGPoint) -> (id: String, action: @MainActor () -> Void)? {
        guard let target = targets.values
            .filter({ $0.frame.contains(point) })
            .sorted(by: { $0.zIndex < $1.zIndex })
            .last else {
            return nil
        }
        return (target.id, target.action)
    }
}

private struct IsInteractiveDesktopCanvasKey: EnvironmentKey {
    static let defaultValue = true
}

public extension EnvironmentValues {
    var isInteractiveDesktopCanvas: Bool {
        get { self[IsInteractiveDesktopCanvasKey.self] }
        set { self[IsInteractiveDesktopCanvasKey.self] = newValue }
    }
}

private struct DesktopClickTargetModifier: ViewModifier {
    @Environment(\.isInteractiveDesktopCanvas) private var isInteractiveCanvas
    let id: String
    let zIndex: Double
    let registry: DesktopHitRegistry?
    let action: @MainActor () -> Void

    func body(content: Content) -> some View {
        if let registry, isInteractiveCanvas {
            content
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onChange(of: proxy.frame(in: .named("DesktopCanvas")), initial: true) { _, newFrame in
                                registry.register(id: id, frame: newFrame, zIndex: zIndex, action: action)
                            }
                            .onDisappear {
                                registry.unregister(id: id)
                            }
                    }
                )
        } else {
            content
        }
    }
}

public extension View {
    func desktopClickTarget(
        id: String,
        zIndex: Double = 100,
        registry: DesktopHitRegistry?,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        modifier(DesktopClickTargetModifier(id: id, zIndex: zIndex, registry: registry, action: action))
    }
}
