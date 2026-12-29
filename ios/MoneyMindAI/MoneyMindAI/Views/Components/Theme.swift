import SwiftUI
import UIKit

/// MoneyMind AI — iOS 27 Liquid Glass (Apple Premium Light) Design System
enum MoneyMindTheme {
    // Luminous Light Surfaces
    static let background = Color(hex: "#F4F7FC")
    static let surface = Color.white
    static let secondarySurface = Color(hex: "#EEF3FA")

    // Typography Colors
    static let textPrimary = Color(hex: "#0B132B")
    static let textSecondary = Color(hex: "#5B6B82")
    static let textTertiary = Color(hex: "#94A3B8")

    // Brand & Semantic Colors (Matched to MoneyMind Logo Cobalt/Sapphire)
    static let accent = Color(hex: "#1A56DB")
    static let accentDeep = Color(hex: "#163B8A")
    static let accentSky = Color(hex: "#38BDF8")
    static let accentSoft = Color(hex: "#EAF2FF")
    static let income = Color(hex: "#10B981")
    static let incomeSoft = Color(hex: "#E6FBF3")
    static let expense = Color(hex: "#EF4444")
    static let expenseSoft = Color(hex: "#FEECEC")
    static let warning = Color(hex: "#F59E0B")
    static let warningSoft = Color(hex: "#FFF8E6")

    // Restrained iOS 27 AI Signature Gradient
    static let aiGradient = LinearGradient(
        colors: [Color(hex: "#1640A6"), Color(hex: "#1A56DB"), Color(hex: "#0EA5E9")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Liquid Glass Specular Rim Highlight
    static let glassRimGradient = LinearGradient(
        colors: [
            Color.white.opacity(0.92),
            Color.white.opacity(0.45),
            Color(hex: "#1A56DB").opacity(0.14),
            Color.white.opacity(0.75)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let hairline = Color(hex: "#1A56DB").opacity(0.08)
    static let softShadow = Color(hex: "#163B8A").opacity(0.065)
}

/// Shared App Preferences stored in UserDefaults (backwards-compatible with existing local store)
enum AppPreferences {
    private static let budgetKey = "mm_monthly_budget_limit"
    private static let hapticsKey = "mm_haptics_enabled"
    private static let openAIModelKey = "mm_openai_model"
    private static let speechEngineKey = "mm_speech_engine"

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

    static var openAIModel: String {
        get { UserDefaults.standard.string(forKey: openAIModelKey) ?? "gpt-4o-mini" }
        set { UserDefaults.standard.set(newValue, forKey: openAIModelKey) }
    }

    /// "auto" (Whisper when OpenAI key set, else Apple Speech), "openai_whisper", or "apple_speech"
    static var speechEngine: String {
        get { UserDefaults.standard.string(forKey: speechEngineKey) ?? "auto" }
        set { UserDefaults.standard.set(newValue, forKey: speechEngineKey) }
    }

    static func triggerImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func triggerSuccess() {
        guard hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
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

/// Luminous pearlescent light canvas with subtle ambient cobalt/sky refraction orbs
/// so iOS 27 `.ultraThinMaterial` glass surfaces catch light naturally.
struct LiquidGlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: "#F8FAFF"),
                    Color(hex: "#F1F5FC"),
                    Color(hex: "#F7FAFF")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#2563EB").opacity(0.11), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 210
                    )
                )
                .frame(width: 420, height: 420)
                .offset(x: 130, y: -240)
                .allowsHitTesting(false)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#0EA5E9").opacity(0.09), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 190
                    )
                )
                .frame(width: 380, height: 380)
                .offset(x: -140, y: 120)
                .allowsHitTesting(false)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#6366F1").opacity(0.06), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 170
                    )
                )
                .frame(width: 340, height: 340)
                .offset(x: 110, y: 340)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

/// iOS 27 Liquid Glass Card Modifier — translucent frosted material + luminous specular rim
struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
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
                                    Color.white.opacity(0.76),
                                    Color.white.opacity(0.54)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1.15)
            )
            .shadow(color: MoneyMindTheme.softShadow, radius: 18, x: 0, y: 8)
            .shadow(color: Color.white.opacity(0.55), radius: 1, x: 0, y: -0.5)
    }
}

struct AppleGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.white.opacity(0.58))
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1.1)
            )
            .shadow(color: MoneyMindTheme.softShadow, radius: 18, x: 0, y: 8)
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    var tint: Color = MoneyMindTheme.accent

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(Color.white.opacity(0.66))
                    Capsule().fill(tint.opacity(0.07))
                }
            )
            .overlay(
                Capsule()
                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1)
            )
            .shadow(color: MoneyMindTheme.softShadow.opacity(0.7), radius: 8, x: 0, y: 3)
    }
}

extension View {
    /// Unified iOS 27 Liquid Glass card used across the entire app
    func appleCard(cornerRadius: CGFloat = 24, padding: CGFloat = 18) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func liquidGlassCard(cornerRadius: CGFloat = 24, padding: CGFloat = 18) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func appleGlass(cornerRadius: CGFloat = 24) -> some View {
        modifier(AppleGlassModifier(cornerRadius: cornerRadius))
    }

    func liquidGlassPill(tint: Color = MoneyMindTheme.accent) -> some View {
        modifier(LiquidGlassPillModifier(tint: tint))
    }
}
