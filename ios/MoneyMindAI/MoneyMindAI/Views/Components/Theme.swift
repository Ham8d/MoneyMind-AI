import SwiftUI
import UIKit

/// MoneyMind AI — iOS 27 Liquid Glass (Apple Premium Light) Design System
enum MoneyMindTheme {
    // Luminous Light Surfaces
    static let background = Color(hex: "#EFF4FC")
    static let surface = Color.white
    static let secondarySurface = Color(hex: "#E8EFFA")

    // Typography Colors
    static let textPrimary = Color(hex: "#0A1228")
    static let textSecondary = Color(hex: "#52637D")
    static let textTertiary = Color(hex: "#8A9AB2")

    // Brand & Semantic Colors (Matched to MoneyMind Logo Cobalt/Sapphire)
    static let accent = Color(hex: "#1A56DB")
    static let accentDeep = Color(hex: "#14388C")
    static let accentSky = Color(hex: "#38BDF8")
    static let accentSoft = Color(hex: "#E6F0FF")
    static let income = Color(hex: "#10B981")
    static let incomeSoft = Color(hex: "#E2F9F0")
    static let expense = Color(hex: "#EF4444")
    static let expenseSoft = Color(hex: "#FEE7E7")
    static let warning = Color(hex: "#F59E0B")
    static let warningSoft = Color(hex: "#FFF5DB")

    // Restrained iOS 27 AI Signature Gradient
    static let aiGradient = LinearGradient(
        colors: [Color(hex: "#153EA2"), Color(hex: "#1A56DB"), Color(hex: "#0EA5E9")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // True iOS 27 Liquid Glass Specular Rim Highlight
    static let glassRimGradient = LinearGradient(
        colors: [
            Color.white.opacity(0.98),
            Color.white.opacity(0.55),
            Color(hex: "#1A56DB").opacity(0.18),
            Color.white.opacity(0.88)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Subtle top specular light reflection across glass cards
    static let glassTopSheen = LinearGradient(
        colors: [
            Color.white.opacity(0.68),
            Color.white.opacity(0.22),
            Color.white.opacity(0.05)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let hairline = Color(hex: "#1A56DB").opacity(0.10)
    static let softShadow = Color(hex: "#14388C").opacity(0.085)
}

/// Shared App Preferences stored in UserDefaults (backwards-compatible with existing local store)
enum AppPreferences {
    private static let weeklyBudgetKey = "mm_weekly_budget_limit"
    private static let budgetKey = "mm_monthly_budget_limit"
    private static let hapticsKey = "mm_haptics_enabled"

    static var weeklyBudgetLimit: Double {
        get { UserDefaults.standard.double(forKey: weeklyBudgetKey) }
        set { UserDefaults.standard.set(max(0, newValue), forKey: weeklyBudgetKey) }
    }

    static var monthlyBudgetLimit: Double {
        get { UserDefaults.standard.double(forKey: budgetKey) }
        set { UserDefaults.standard.set(max(0, newValue), forKey: budgetKey) }
    }

    static var hapticsEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: hapticsKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: hapticsKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: hapticsKey) }
    }

    static func triggerImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func triggerSuccess() {
        guard hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func triggerWarning() {
        guard hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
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

/// Luminous pearlescent light mesh canvas with vivid-yet-airy sapphire/sky/indigo refraction orbs
/// so iOS 27 `.ultraThinMaterial` glass surfaces visibly refract light like sculpted liquid glass.
struct LiquidGlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: "#F2F7FF"),
                    Color(hex: "#E8F0FC"),
                    Color(hex: "#F4F8FF")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Top-right cobalt refraction orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#2563EB").opacity(0.20), Color(hex: "#38BDF8").opacity(0.06), Color.clear],
                        center: .center,
                        startRadius: 12,
                        endRadius: 230
                    )
                )
                .frame(width: 460, height: 460)
                .offset(x: 135, y: -250)
                .allowsHitTesting(false)

            // Mid-left sky refraction orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#0EA5E9").opacity(0.18), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 205
                    )
                )
                .frame(width: 410, height: 410)
                .offset(x: -145, y: 80)
                .allowsHitTesting(false)

            // Lower-right soft indigo refraction orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#6366F1").opacity(0.14), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 195
                    )
                )
                .frame(width: 390, height: 390)
                .offset(x: 120, y: 310)
                .allowsHitTesting(false)

            // Subtle emerald shimmer orb bottom-left
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#10B981").opacity(0.09), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 160
                    )
                )
                .frame(width: 320, height: 320)
                .offset(x: -110, y: 410)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

/// Multi-layer iOS 27 Liquid Glass Card Modifier:
/// Frosted `.ultraThinMaterial` + translucent diagonal light sheen + top specular lens highlight + dual-tone glass rim
struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 26
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.56),
                                    Color.white.opacity(0.30),
                                    Color(hex: "#EAF2FF").opacity(0.36)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // Top inner liquid glass light reflection band
                    VStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(MoneyMindTheme.glassTopSheen)
                            .frame(height: 36)
                            .blur(radius: 1.5)
                        Spacer(minLength: 0)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1.35)
            )
            .shadow(color: MoneyMindTheme.softShadow, radius: 20, x: 0, y: 10)
            .shadow(color: Color.white.opacity(0.70), radius: 1.5, x: 0, y: -1)
    }
}

struct AppleGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 26

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.52), Color.white.opacity(0.24)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1.3)
            )
            .shadow(color: MoneyMindTheme.softShadow, radius: 20, x: 0, y: 10)
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    var tint: Color = MoneyMindTheme.accent

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.62), Color.white.opacity(0.32)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Capsule().fill(tint.opacity(0.08))
                }
            )
            .overlay(
                Capsule()
                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1.2)
            )
            .shadow(color: MoneyMindTheme.softShadow.opacity(0.75), radius: 10, x: 0, y: 4)
    }
}

extension View {
    /// Unified iOS 27 Liquid Glass card used across the entire app
    func appleCard(cornerRadius: CGFloat = 26, padding: CGFloat = 18) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func liquidGlassCard(cornerRadius: CGFloat = 26, padding: CGFloat = 18) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func appleGlass(cornerRadius: CGFloat = 26) -> some View {
        modifier(AppleGlassModifier(cornerRadius: cornerRadius))
    }

    func liquidGlassPill(tint: Color = MoneyMindTheme.accent) -> some View {
        modifier(LiquidGlassPillModifier(tint: tint))
    }
}
