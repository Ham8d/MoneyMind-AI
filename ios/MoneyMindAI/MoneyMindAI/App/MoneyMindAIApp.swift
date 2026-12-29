import SwiftUI

@main
struct MoneyMindAIApp: App {
    @State private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if appState.isCheckingSession {
                    ZStack {
                        MoneyMindTheme.background.ignoresSafeArea()
                        VStack(spacing: 16) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .fill(MoneyMindTheme.aiGradient)
                                    .frame(width: 72, height: 72)
                                Image(systemName: "waveform")
                                    .font(.system(size: 30, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            ProgressView()
                                .tint(MoneyMindTheme.accent)
                        }
                    }
                } else if !appState.isAuthenticated {
                    AuthView()
                } else if appState.isBiometricLocked {
                    BiometricLockView()
                } else {
                    MainTabView()
                }
            }
            .environment(appState)
            .preferredColorScheme(.light)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_IQ"))
            .task {
                await appState.bootstrap()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    appState.lockIfBiometricEnabled()
                }
            }
        }
    }
}
