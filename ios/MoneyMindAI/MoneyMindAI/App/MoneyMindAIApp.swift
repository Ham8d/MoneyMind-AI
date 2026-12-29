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
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_IQ"))
            .onAppear {
                appState.appearanceMode.applyToActiveWindows(animated: false)
            }
            .onChange(of: appState.appearanceMode) { _, newMode in
                newMode.applyToActiveWindows(animated: true)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    appState.lockIfBiometricEnabled()
                } else if newPhase == .active {
                    appState.appearanceMode.applyToActiveWindows(animated: false)
                }
            }
        }
    }
}
