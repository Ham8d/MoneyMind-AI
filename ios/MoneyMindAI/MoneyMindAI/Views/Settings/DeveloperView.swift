import SwiftUI

struct DeveloperView: View {
    @Environment(\.openURL) private var openURL

    private let telegramURL = URL(string: "https://t.me/mb_17")!
    private let whatsappURL = URL(string: "https://wa.me/9647901575371")!

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                // Developer Identity Card
                VStack(spacing: 14) {
                    BrandLogoView(size: 92, showGlow: true)

                    VStack(spacing: 5) {
                        Text("محمد باسم")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)

                        Text("Mohammed Bassem")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.textSecondary)

                        Text("مطوّر تطبيق MoneyMind AI")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .liquidGlassPill()
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity)
                .liquidGlassCard(cornerRadius: 28, padding: 24)

                // Direct Contact Links
                VStack(alignment: .leading, spacing: 14) {
                    Text("روابط التواصل")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)

                    Button {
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
                .liquidGlassCard()

                Text("Developed by Mohammed Bassem")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textTertiary)
                    .padding(.top, 8)
            }
            .padding(18)
        }
        .background(LiquidGlassBackground())
        .navigationTitle("عن المطور – Developer")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func contactRow(title: String, subtitle: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.14))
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
        .padding(.vertical, 4)
    }
}
