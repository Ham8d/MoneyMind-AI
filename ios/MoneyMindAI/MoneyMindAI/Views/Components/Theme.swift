import SwiftUI

/// MoneyMind AI — Apple Premium Light (iOS 27 Inspired) Design Tokens
enum MoneyMindTheme {
    // Surfaces
    static let background = Color(hex: "#F7F8FA")
    static let surface = Color.white
    static let secondarySurface = Color(hex: "#F1F4F9")

    // Typography Colors
    static let textPrimary = Color(hex: "#0F172A")
    static let textSecondary = Color(hex: "#64748B")
    static let textTertiary = Color(hex: "#94A3B8")

    // Brand & Semantic Colors
    static let accent = Color(hex: "#1A56DB")
    static let accentSoft = Color(hex: "#EFF6FF")
    static let income = Color(hex: "#10B981")
    static let incomeSoft = Color(hex: "#ECFDF5")
    static let expense = Color(hex: "#EF4444")
    static let expenseSoft = Color(hex: "#FEF2F2")
    static let warning = Color(hex: "#F59E0B")
    static let warningSoft = Color(hex: "#FFFBEB")

    // Restrained AI Signature Gradient
    static let aiGradient = LinearGradient(
        colors: [Color(hex: "#1A56DB"), Color(hex: "#4F46E5"), Color(hex: "#0EA5E9")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let hairline = Color.black.opacity(0.055)
    static let softShadow = Color.black.opacity(0.045)
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (26, 86, 219)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

struct AppleCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(MoneyMindTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(MoneyMindTheme.hairline, lineWidth: 1)
            )
            .shadow(color: MoneyMindTheme.softShadow, radius: 14, x: 0, y: 6)
    }
}

struct AppleGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.65), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 18, x: 0, y: 8)
    }
}

extension View {
    func appleCard(cornerRadius: CGFloat = 22, padding: CGFloat = 18) -> some View {
        modifier(AppleCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func appleGlass(cornerRadius: CGFloat = 24) -> some View {
        modifier(AppleGlassModifier(cornerRadius: cornerRadius))
    }
}
