import SwiftUI

struct BiometricLockView: View {
    @Environment(AppState.self) private var appState
    @State private var failedAttempt = false

    private var biometric: BiometricKind {
        BiometricAuthManager.shared.availableBiometric
    }

    var body: some View {
        ZStack {
            MoneyMindTheme.background.ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(MoneyMindTheme.accentSoft)
                        .frame(width: 96, height: 96)

                    Image(systemName: biometric.iconName)
                        .font(.system(size: 42, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.accent)
                }

                VStack(spacing: 8) {
                    Text("MoneyMind AI مقفل")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)

                    Text("استخدم \(biometric.titleAr) للوصول الآمن إلى بياناتك المالية")
                        .font(.system(size: 15))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }

                if failedAttempt {
                    Text("تعذر التحقق، يرجى المحاولة مجدداً")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.expense)
                }

                Button {
                    Task { await triggerUnlock() }
                } label: {
                    Label("فتح باستخدام \(biometric.titleAr)", systemImage: biometric.iconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 15)
                        .background(MoneyMindTheme.aiGradient)
                        .clipShape(Capsule())
                        .shadow(color: MoneyMindTheme.accent.opacity(0.25), radius: 14, y: 6)
                }
                .padding(.top, 8)

                Spacer()
            }
            .padding(24)
        }
        .task {
            await triggerUnlock()
        }
    }

    private func triggerUnlock() async {
        failedAttempt = false
        let unlocked = await appState.unlockWithBiometrics()
        if !unlocked {
            failedAttempt = true
        }
    }
}
