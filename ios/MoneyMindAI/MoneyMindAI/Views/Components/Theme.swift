import SwiftUI
import UIKit

enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case light = "light"
    case dark = "dark"
    case system = "system"

    var id: String { rawValue }

    var titleAr: String {
        switch self {
        case .light: return "فاتح (Light)"
        case .dark: return "داكن زجاجي (Dark Glass)"
        case .system: return "تلقائي حسب الجهاز"
        }
    }

    var shortTitleAr: String {
        switch self {
        case .light: return "فاتح"
        case .dark: return "داكن"
        case .system: return "تلقائي"
        }
    }

    var iconName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }

    var uiInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return .unspecified
        }
    }

    /// Applies the selected appearance immediately to every active UIWindow (including presented sheets,
    /// navigation bars, alerts, and keyboards) without requiring the user to close or restart the app.
    @MainActor
    func applyToActiveWindows(animated: Bool = true) {
        let style = uiInterfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if animated {
                    UIView.transition(
                        with: window,
                        duration: 0.22,
                        options: [.transitionCrossDissolve, .allowAnimatedContent, .allowUserInteraction]
                    ) {
                        window.overrideUserInterfaceStyle = style
                    }
                } else {
                    window.overrideUserInterfaceStyle = style
                }
            }
        }
    }
}

/// Masroofi — Adaptive Light & Dark iOS 27 Liquid Glass Design System
enum MoneyMindTheme {
    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    private static func uiColor(hex: String, alpha: CGFloat = 1.0) -> UIColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: alpha)
    }

    // Adaptive Surfaces
    static let background = dynamicColor(light: uiColor(hex: "#EFF4FC"), dark: uiColor(hex: "#060B17"))
    static let surface = dynamicColor(light: .white, dark: uiColor(hex: "#111A2E"))
    static let secondarySurface = dynamicColor(light: uiColor(hex: "#E8EFFA"), dark: uiColor(hex: "#172238"))
    static let cardInnerSurface = dynamicColor(light: UIColor.white.withAlphaComponent(0.62), dark: UIColor.white.withAlphaComponent(0.08))
    static let cardInnerBorder = dynamicColor(light: UIColor.white.withAlphaComponent(0.85), dark: UIColor.white.withAlphaComponent(0.14))

    // Adaptive Typography Colors
    static let textPrimary = dynamicColor(light: uiColor(hex: "#0A1228"), dark: uiColor(hex: "#F8FAFC"))
    static let textSecondary = dynamicColor(light: uiColor(hex: "#52637D"), dark: uiColor(hex: "#9FB0C9"))
    static let textTertiary = dynamicColor(light: uiColor(hex: "#8A9AB2"), dark: uiColor(hex: "#6B7F9E"))

    // Brand & Semantic Colors (Matched to MoneyMind Logo Cobalt/Sapphire)
    static let accent = dynamicColor(light: uiColor(hex: "#1A56DB"), dark: uiColor(hex: "#60A5FA"))
    static let accentDeep = dynamicColor(light: uiColor(hex: "#14388C"), dark: uiColor(hex: "#3B82F6"))
    static let accentSky = Color(hex: "#38BDF8")
    static let accentSoft = dynamicColor(light: uiColor(hex: "#E6F0FF"), dark: uiColor(hex: "#1E3A8A", alpha: 0.36))
    static let income = dynamicColor(light: uiColor(hex: "#10B981"), dark: uiColor(hex: "#34D399"))
    static let incomeSoft = dynamicColor(light: uiColor(hex: "#E2F9F0"), dark: uiColor(hex: "#064E3B", alpha: 0.48))
    static let expense = dynamicColor(light: uiColor(hex: "#EF4444"), dark: uiColor(hex: "#F87171"))
    static let expenseSoft = dynamicColor(light: uiColor(hex: "#FEE7E7"), dark: uiColor(hex: "#7F1D1D", alpha: 0.48))
    static let warning = dynamicColor(light: uiColor(hex: "#F59E0B"), dark: uiColor(hex: "#FBBF24"))
    static let warningSoft = dynamicColor(light: uiColor(hex: "#FFF5DB"), dark: uiColor(hex: "#78350F", alpha: 0.48))

    // Restrained iOS 27 AI Signature Gradient
    static let aiGradient = LinearGradient(
        colors: [Color(hex: "#153EA2"), Color(hex: "#1A56DB"), Color(hex: "#0EA5E9")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Adaptive Liquid Glass Rim Border
    static func glassRimGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color.white.opacity(0.28),
                    Color.white.opacity(0.08),
                    Color(hex: "#38BDF8").opacity(0.22),
                    Color.white.opacity(0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [
                Color.white.opacity(0.98),
                Color.white.opacity(0.55),
                Color(hex: "#1A56DB").opacity(0.18),
                Color.white.opacity(0.88)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // Backwards-compatible static rim gradient (adaptive via dynamicColor endpoints)
    static let glassRimGradient = LinearGradient(
        colors: [
            dynamicColor(light: UIColor.white.withAlphaComponent(0.96), dark: UIColor.white.withAlphaComponent(0.28)),
            dynamicColor(light: UIColor.white.withAlphaComponent(0.52), dark: UIColor.white.withAlphaComponent(0.08)),
            dynamicColor(light: uiColor(hex: "#1A56DB", alpha: 0.18), dark: uiColor(hex: "#38BDF8", alpha: 0.22)),
            dynamicColor(light: UIColor.white.withAlphaComponent(0.86), dark: UIColor.white.withAlphaComponent(0.16))
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let hairline = dynamicColor(light: uiColor(hex: "#1A56DB", alpha: 0.10), dark: UIColor.white.withAlphaComponent(0.10))
    static let softShadow = dynamicColor(light: uiColor(hex: "#14388C", alpha: 0.085), dark: UIColor.black.withAlphaComponent(0.45))
}

/// Shared App Preferences stored in UserDefaults (backwards-compatible with existing local store)
enum AppPreferences {
    private static let weeklyBudgetKey = "mm_weekly_budget_limit"
    private static let budgetKey = "mm_monthly_budget_limit"
    private static let hapticsKey = "mm_haptics_enabled"
    private static let privacyModeKey = "mm_privacy_mode_enabled"
    private static let appearanceModeKey = "mm_appearance_mode"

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

    static var privacyModeEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: privacyModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: privacyModeKey) }
    }

    static var appearanceMode: AppAppearanceMode {
        get {
            let raw = UserDefaults.standard.string(forKey: appearanceModeKey) ?? AppAppearanceMode.light.rawValue
            return AppAppearanceMode(rawValue: raw) ?? .light
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: appearanceModeKey)
        }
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

/// Adaptive Light & Dark Liquid Glass ambient refraction canvas.
/// Light: pearlescent airy sky mesh. Dark: obsidian midnight aurora mesh.
struct LiquidGlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(hex: "#050914"),
                        Color(hex: "#0A1326"),
                        Color(hex: "#060B18")
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(hex: "#F2F7FF"),
                        Color(hex: "#E8F0FC"),
                        Color(hex: "#F4F8FF")
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            // Top-right cobalt refraction orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: "#2563EB").opacity(colorScheme == .dark ? 0.30 : 0.20),
                            Color(hex: "#38BDF8").opacity(colorScheme == .dark ? 0.10 : 0.06),
                            Color.clear
                        ],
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
                        colors: [Color(hex: "#0EA5E9").opacity(colorScheme == .dark ? 0.24 : 0.18), Color.clear],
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
                        colors: [Color(hex: "#6366F1").opacity(colorScheme == .dark ? 0.22 : 0.14), Color.clear],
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
                        colors: [Color(hex: "#10B981").opacity(colorScheme == .dark ? 0.14 : 0.09), Color.clear],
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

/// Multi-layer Adaptive iOS 27 Liquid Glass Card Modifier
struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 26
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: isDark
                                    ? [Color.white.opacity(0.09), Color(hex: "#1E293B").opacity(0.32), Color(hex: "#0F172A").opacity(0.42)]
                                    : [Color.white.opacity(0.56), Color.white.opacity(0.30), Color(hex: "#EAF2FF").opacity(0.36)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // Top inner liquid glass light reflection band
                    VStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: isDark
                                        ? [Color.white.opacity(0.14), Color.white.opacity(0.03), Color.clear]
                                        : [Color.white.opacity(0.68), Color.white.opacity(0.22), Color.white.opacity(0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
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
                    .stroke(MoneyMindTheme.glassRimGradient(for: colorScheme), lineWidth: 1.35)
            )
            .shadow(color: isDark ? Color.black.opacity(0.42) : MoneyMindTheme.softShadow, radius: 20, x: 0, y: 10)
            .shadow(color: isDark ? Color.white.opacity(0.06) : Color.white.opacity(0.70), radius: 1.5, x: 0, y: -1)
    }
}

struct AppleGlassModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 26

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: isDark
                                    ? [Color.white.opacity(0.09), Color.white.opacity(0.03)]
                                    : [Color.white.opacity(0.52), Color.white.opacity(0.24)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(MoneyMindTheme.glassRimGradient(for: colorScheme), lineWidth: 1.3)
            )
            .shadow(color: isDark ? Color.black.opacity(0.42) : MoneyMindTheme.softShadow, radius: 20, x: 0, y: 10)
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = MoneyMindTheme.accent

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        content
            .background(
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(
                        LinearGradient(
                            colors: isDark
                                ? [Color.white.opacity(0.11), Color.white.opacity(0.04)]
                                : [Color.white.opacity(0.62), Color.white.opacity(0.32)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Capsule().fill(tint.opacity(isDark ? 0.14 : 0.08))
                }
            )
            .overlay(
                Capsule()
                    .stroke(MoneyMindTheme.glassRimGradient(for: colorScheme), lineWidth: 1.2)
            )
            .shadow(color: isDark ? Color.black.opacity(0.35) : MoneyMindTheme.softShadow.opacity(0.75), radius: 10, x: 0, y: 4)
    }
}

extension View {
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
