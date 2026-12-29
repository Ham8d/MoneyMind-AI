import SwiftUI

/// MoneyMind AI official brand logo framed in an iOS 27 Liquid Glass squircle.
struct BrandLogoView: View {
    var size: CGFloat = 44
    var showGlow: Bool = false

    private var cornerRadius: CGFloat {
        size * 0.26
    }

    var body: some View {
        ZStack {
            if showGlow {
                RoundedRectangle(cornerRadius: cornerRadius + 4, style: .continuous)
                    .fill(MoneyMindTheme.accent.opacity(0.18))
                    .frame(width: size + 8, height: size + 8)
                    .blur(radius: 10)
            }

            Image("AppLogo")
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(MoneyMindTheme.glassRimGradient, lineWidth: size >= 56 ? 1.5 : 1)
                )
                .shadow(color: MoneyMindTheme.accentDeep.opacity(0.14), radius: size >= 56 ? 14 : 6, x: 0, y: size >= 56 ? 6 : 3)
        }
        .accessibilityLabel("شعار MoneyMind AI")
    }
}
