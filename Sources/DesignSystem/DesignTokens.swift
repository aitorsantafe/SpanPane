import SwiftUI

/// Tokens de diseño centralizados para SpanPane.
/// Mapeo directo de `replica/design/tokens.json` para que ninguna vista use hex directos.
public enum DesignTokens {
    public enum Colors {
        public static let bg = Color(hex: 0x0B0F17)
        public static let trackpadOledBg = Color(hex: 0x05070B)
        public static let surface = Color(hex: 0x161B26)
        public static let surfaceElevated = Color(hex: 0x212836)
        public static let border = Color(hex: 0x2E3646)
        public static let borderInput = Color(hex: 0x6E7A8D)

        public static let text = Color(hex: 0xF3F5F8)
        public static let textMuted = Color(hex: 0xA2ADBD)

        // Paleta de marca SpanPane (cobre cálido de alto contraste)
        public static let accent = Color(hex: 0xFF9F5A)
        public static let onAccent = Color(hex: 0x0B0F17)

        public static let danger = Color(hex: 0xF87171)
        public static let success = Color(hex: 0x4ADE80)
        public static let warning = Color(hex: 0xFBBF24)

        public static let lightBg = Color(hex: 0xFFFFFF)
        public static let lightSurface = Color(hex: 0xF4F5F7)
        public static let lightBorder = Color(hex: 0xD8DCE3)
        public static let lightText = Color(hex: 0x14171C)
        public static let lightTextMuted = Color(hex: 0x525B68)
    }

    public enum Space {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 8
        public static let sm: CGFloat = 12
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 20
        public static let xl: CGFloat = 24
        public static let xxl: CGFloat = 32
        public static let xxxl: CGFloat = 48
    }

    public enum Radius {
        public static let sm: CGFloat = 6
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 22
        public static let pill: CGFloat = 999
    }

    public enum Layout {
        public static let companionMaxWidth: CGFloat = 480
        public static let statusBarHeight: CGFloat = 28
        public static let dockHeight: CGFloat = 58
        public static let windowTitlebarHeight: CGFloat = 32
        public static let windowTabStripHeight: CGFloat = 32
        public static let windowToolbarHeight: CGFloat = 38
        public static let windowMinSize = CGSize(width: 280, height: 220)
    }

    public enum Typography {
        public static let xs = Font.system(size: 12, weight: .medium)
        public static let sm = Font.system(size: 14, weight: .regular)
        public static let smMedium = Font.system(size: 14, weight: .medium)
        public static let base = Font.system(size: 16, weight: .regular)
        public static let baseSemibold = Font.system(size: 16, weight: .semibold)
        public static let lg = Font.system(size: 20, weight: .semibold)
        public static let xl = Font.system(size: 24, weight: .bold)
        public static let display = Font.system(size: 32, weight: .bold)
        public static let monoSm = Font.system(size: 13, weight: .regular, design: .monospaced)
    }
}

public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
