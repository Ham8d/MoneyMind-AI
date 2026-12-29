import SwiftUI

@main
struct MoneyMindAIApp: App {
    @State private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                if appState.isBiometricLocked {
                    BiometricLockView()
                } else {
                    MainTabView()
                }
            }
            .environment(appState)
            .preferredColorScheme(appState.appearanceMode.colorScheme)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_IQ"))
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    appState.lockIfBiometricEnabled()
                }
            }
        }
    }
}
