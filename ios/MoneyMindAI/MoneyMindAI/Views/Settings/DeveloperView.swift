import SwiftUI

/// iOS 27 Liquid Glass swipeable bottom sheet for Developer information.
struct DeveloperView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private let telegramURL = URL(string: "https://t.me/mb_17")!
    private let whatsappURL = URL(string: "https://wa.me/9647901575371")!

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            // Luminous adaptive iOS 27 Liquid Glass refraction tint layered over .ultraThinMaterial sheet background
            LinearGradient(
                colors: isDark
                    ? [Color(hex: "#080E1F").opacity(0.56), Color(hex: "#0F1D3A").opacity(0.42), Color(hex: "#070C1A").opacity(0.60)]
                    : [Color.white.opacity(0.45), Color(hex: "#EAF2FF").opacity(0.32), Color.white.opacity(0.50)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#1A56DB").opacity(0.16), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 180
                    )
                )
                .frame(width: 340, height: 340)
                .offset(x: 90, y: -170)
                .allowsHitTesting(false)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#0EA5E9").opacity(0.12), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 160
                    )
                )
                .frame(width: 300, height: 300)
                .offset(x: -110, y: 180)
                .allowsHitTesting(false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // Top Sheet Header Bar
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(MoneyMindTheme.accent)
                            Text("عن المطور – Developer")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .liquidGlassPill()

                        Spacer()

                        Button {
                            AppPreferences.triggerImpact(.light)
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                                .frame(width: 34, height: 34)
                                .liquidGlassPill(tint: MoneyMindTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 10)

                    // Developer Identity Liquid Glass Card
                    VStack(spacing: 14) {
                        BrandLogoView(size: 86, showGlow: true)

                        VStack(spacing: 5) {
                            Text("محمد باسم")
                                .font(.system(size: 25, weight: .bold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)

                            Text("Mohammed Bassem")
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(MoneyMindTheme.textSecondary)

                            Text("مطوّر تطبيق MoneyMind AI")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.accent)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 6)
                                .liquidGlassPill()
                                .padding(.top, 4)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .liquidGlassCard(cornerRadius: 28, padding: 22)

                    // Direct Contact Links Glass Card
                    VStack(alignment: .leading, spacing: 14) {
                        Text("روابط التواصل المباشر")
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)

                        Button {
                            AppPreferences.triggerImpact(.light)
                            openURL(telegramURL)
                        } label: {
                            contactRow(
                                title: "Telegram",
                                subtitle: "@mb_17",
                                icon: "paperplane.fill",
                                tint: Color(hex: "#0088CC")
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(MoneyMindTheme.hairline)

                        Button {
                            AppPreferences.triggerImpact(.light)
                            openURL(whatsappURL)
                        } label: {
                            contactRow(
                                title: "WhatsApp",
                                subtitle: "+964 790 157 5371",
                                icon: "message.fill",
                                tint: Color(hex: "#25D366")
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .liquidGlassCard(cornerRadius: 26, padding: 18)

                    VStack(spacing: 4) {
                        Text("Developed by Mohammed Bassem")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                        Text("اسحب القائمة للأسفل للإغلاق")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.textTertiary)
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 12)
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
            }
        }
    }

    private func contactRow(title: String, subtitle: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.15))
                    .frame(width: 46, height: 46)
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
            }

            Spacer()

            Image(systemName: "arrow.up.left.square")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(MoneyMindTheme.textTertiary)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
