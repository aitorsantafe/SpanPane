import SwiftUI

// MARK: - PrimaryCTA

public enum CTAVariant {
    case primary
    case secondary
    case ghost
    case danger
}

public enum CTASize {
    case sm, md, lg

    var height: CGFloat {
        switch self {
        case .sm: 36
        case .md: 44
        case .lg: 52
        }
    }
}

public struct PrimaryCTA: View {
    private let title: String
    private let systemImage: String?
    private let variant: CTAVariant
    private let size: CTASize
    private let isLoading: Bool
    private let isDisabled: Bool
    private let fullWidth: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        systemImage: String? = nil,
        variant: CTAVariant = .primary,
        size: CTASize = .lg,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        fullWidth: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
        self.size = size
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.fullWidth = fullWidth
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Space.xs) {
                if isLoading {
                    ProgressView()
                        .tint(foregroundColor)
                        .accessibilityLabel("Cargando")
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .semibold))
                }
                Text(title)
                    .font(DesignTokens.Typography.baseSemibold)
                    .lineLimit(1)
            }
            .foregroundStyle(foregroundColor)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: size.height)
            .padding(.horizontal, DesignTokens.Space.md)
            .background(backgroundColor)
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                    .stroke(borderColor, lineWidth: variant == .secondary ? 1 : 0)
            )
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        }
        .buttonStyle(ScalePressButtonStyle())
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.45 : 1.0)
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary: DesignTokens.Colors.onAccent
        case .secondary, .ghost: DesignTokens.Colors.text
        case .danger: DesignTokens.Colors.bg
        }
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary: DesignTokens.Colors.accent
        case .secondary: DesignTokens.Colors.surface
        case .ghost: .clear
        case .danger: DesignTokens.Colors.danger
        }
    }

    private var borderColor: Color {
        variant == .secondary ? DesignTokens.Colors.border : .clear
    }
}

private struct ScalePressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - StatusCard

public enum ConnectionBadgeState: Equatable {
    case connected(String)
    case disconnected(String)
    case warning(String)

    var label: String {
        switch self {
        case .connected(let text), .disconnected(let text), .warning(let text): text
        }
    }

    var tint: Color {
        switch self {
        case .connected: DesignTokens.Colors.success
        case .disconnected: DesignTokens.Colors.textMuted
        case .warning: DesignTokens.Colors.warning
        }
    }

    var iconTint: Color {
        switch self {
        case .connected: DesignTokens.Colors.success
        case .disconnected: DesignTokens.Colors.textMuted
        case .warning: DesignTokens.Colors.warning
        }
    }
}

public struct StatusCard: View {
    private let title: String
    private let systemImage: String
    private let status: ConnectionBadgeState
    private let onSettingsTap: (() -> Void)?

    public init(
        title: String,
        systemImage: String,
        status: ConnectionBadgeState,
        onSettingsTap: (() -> Void)? = nil
    ) {
        self.title = title
        self.systemImage = systemImage
        self.status = status
        self.onSettingsTap = onSettingsTap
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.md) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(status.iconTint)
                .frame(width: 34, height: 34)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(DesignTokens.Typography.baseSemibold)
                    .foregroundStyle(DesignTokens.Colors.text)

                HStack(spacing: 6) {
                    Circle()
                        .fill(status.tint)
                        .frame(width: 7, height: 7)
                    Text(status.label)
                        .font(DesignTokens.Typography.smMedium)
                        .foregroundStyle(status.tint)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 8)

            if let onSettingsTap {
                Button(action: onSettingsTap) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.accent)
                        .frame(width: 38, height: 38)
                        .background(DesignTokens.Colors.surfaceElevated)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(DesignTokens.Colors.border, lineWidth: 1))
                }
                .buttonStyle(ScalePressButtonStyle())
                .accessibilityLabel("Ajustes de \(title)")
            }
        }
        .padding(.horizontal, DesignTokens.Space.md)
        .padding(.vertical, DesignTokens.Space.sm)
        .frame(minHeight: 74)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }
}

// MARK: - QuickToggleTile

public struct QuickToggleTile: View {
    public enum PermissionVisualState {
        case enabled
        case disabled
        case denied
    }

    private let title: String
    private let systemImage: String
    private let state: PermissionVisualState
    private let action: () -> Void

    public init(
        title: String,
        systemImage: String,
        state: PermissionVisualState,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.state = state
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: DesignTokens.Space.xs) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(iconColor)
                Text(title)
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)
                Image(systemName: badgeIcon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(badgeColor)
            }
            .frame(maxWidth: .infinity, minHeight: 86)
            .padding(.vertical, DesignTokens.Space.xs)
            .background(DesignTokens.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                    .stroke(borderColor, lineWidth: 1)
            )
        }
        .buttonStyle(ScalePressButtonStyle())
        .accessibilityLabel(title)
        .accessibilityValue(a11yValue)
        .accessibilityAddTraits(.isButton)
    }

    private var iconColor: Color {
        switch state {
        case .enabled: DesignTokens.Colors.success
        case .disabled: DesignTokens.Colors.textMuted
        case .denied: DesignTokens.Colors.warning
        }
    }

    private var badgeIcon: String {
        switch state {
        case .enabled: "checkmark.circle.fill"
        case .disabled: "circle"
        case .denied: "exclamationmark.triangle.fill"
        }
    }

    private var badgeColor: Color {
        switch state {
        case .enabled: DesignTokens.Colors.success
        case .disabled: DesignTokens.Colors.borderInput
        case .denied: DesignTokens.Colors.warning
        }
    }

    private var borderColor: Color {
        switch state {
        case .enabled: DesignTokens.Colors.success.opacity(0.45)
        case .disabled: DesignTokens.Colors.border
        case .denied: DesignTokens.Colors.warning.opacity(0.6)
        }
    }

    private var a11yValue: String {
        switch state {
        case .enabled: "Activado"
        case .disabled: "Desactivado"
        case .denied: "Permiso denegado"
        }
    }
}

// MARK: - FloatingPillTabBar

public enum CompanionTab: String, CaseIterable, Identifiable {
    case home, settings, support

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .home: "Inicio"
        case .settings: "Ajustes"
        case .support: "Soporte"
        }
    }

    public var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .settings: "gearshape.fill"
        case .support: "envelope.fill"
        }
    }
}

public struct FloatingPillTabBar: View {
    @Binding private var selection: CompanionTab

    public init(selection: Binding<CompanionTab>) {
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.xxs) {
            ForEach(CompanionTab.allCases) { tab in
                let isSelected = selection == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        selection = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 16, weight: .semibold))
                        Text(tab.title)
                            .font(DesignTokens.Typography.xs)
                    }
                    .foregroundStyle(isSelected ? DesignTokens.Colors.accent : DesignTokens.Colors.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSelected ? DesignTokens.Colors.surfaceElevated : .clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityIdentifier("companion-tab-\(tab.rawValue)")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(6)
        .frame(maxWidth: 340)
        .background(DesignTokens.Colors.surface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(DesignTokens.Colors.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
    }
}

// MARK: - WindowTrafficLights

public struct WindowTrafficLights: View {
    private let isActive: Bool
    private let hitRegistry: DesktopHitRegistry?
    private let windowID: UUID?
    private let zIndex: Double
    private let onClose: @MainActor () -> Void
    private let onMinimize: @MainActor () -> Void
    private let onMaximize: @MainActor () -> Void

    public init(
        isActive: Bool = true,
        hitRegistry: DesktopHitRegistry? = nil,
        windowID: UUID? = nil,
        zIndex: Double = 100,
        onClose: @escaping @MainActor () -> Void,
        onMinimize: @escaping @MainActor () -> Void,
        onMaximize: @escaping @MainActor () -> Void
    ) {
        self.isActive = isActive
        self.hitRegistry = hitRegistry
        self.windowID = windowID
        self.zIndex = zIndex
        self.onClose = onClose
        self.onMinimize = onMinimize
        self.onMaximize = onMaximize
    }

    public var body: some View {
        HStack(spacing: 8) {
            trafficButton(
                tint: isActive ? DesignTokens.Colors.danger : DesignTokens.Colors.borderInput,
                symbol: "xmark",
                label: "Cerrar ventana",
                action: onClose
            )
            trafficButton(
                tint: isActive ? DesignTokens.Colors.warning : DesignTokens.Colors.borderInput,
                symbol: "minus",
                label: "Minimizar ventana",
                action: onMinimize
            )
            trafficButton(
                tint: isActive ? DesignTokens.Colors.success : DesignTokens.Colors.borderInput,
                symbol: "arrow.up.left.and.arrow.down.right",
                label: "Maximizar o restaurar ventana",
                action: onMaximize
            )
        }
    }

    private func trafficButton(
        tint: Color,
        symbol: String,
        label: String,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(tint)
                    .frame(width: 14, height: 14)
                Image(systemName: symbol)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(DesignTokens.Colors.bg)
            }
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .modifier(OptionalTrafficClickTarget(
            id: windowID.map { "traffic-\($0.uuidString)-\(label)" },
            zIndex: zIndex,
            registry: hitRegistry,
            action: action
        ))
    }
}

private struct OptionalTrafficClickTarget: ViewModifier {
    let id: String?
    let zIndex: Double
    let registry: DesktopHitRegistry?
    let action: @MainActor () -> Void

    func body(content: Content) -> some View {
        if let id, let registry {
            content.desktopClickTarget(id: id, zIndex: zIndex, registry: registry, action: action)
        } else {
            content
        }
    }
}

// MARK: - VirtualCursorView

public enum VirtualCursorStyle {
    case classicArrow
    case minimalDot
    case highContrast
}

public struct VirtualCursorView: View {
    private let style: VirtualCursorStyle
    private let scale: CGFloat

    public init(style: VirtualCursorStyle = .classicArrow, scale: CGFloat = 1.0) {
        self.style = style
        self.scale = scale
    }

    public var body: some View {
        Group {
            switch style {
            case .classicArrow:
                Image(systemName: "cursorarrow")
                    .font(.system(size: 20 * scale, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .shadow(color: DesignTokens.Colors.bg, radius: 2, x: 0, y: 1)
                    .offset(x: 6 * scale, y: 8 * scale)
            case .minimalDot:
                Circle()
                    .fill(DesignTokens.Colors.accent.opacity(0.85))
                    .frame(width: 16 * scale, height: 16 * scale)
                    .overlay(Circle().stroke(DesignTokens.Colors.bg, lineWidth: 1.5))
            case .highContrast:
                Image(systemName: "cursorarrow.rays")
                    .font(.system(size: 22 * scale, weight: .bold))
                    .foregroundStyle(DesignTokens.Colors.warning)
                    .shadow(color: DesignTokens.Colors.bg, radius: 3)
                    .offset(x: 6 * scale, y: 8 * scale)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
