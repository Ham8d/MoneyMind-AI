import Foundation
import Observation

enum MainTab: Int, CaseIterable, Identifiable {
    case dashboard = 0
    case transactions = 1
    case voice = 2
    case analytics = 3
    case assistant = 4

    var id: Int { rawValue }
}

/// Global observable app state initialized synchronously on launch so the app
/// opens straight to Dashboard in 0ms without ever getting stuck on a loading screen.
@MainActor
@Observable
final class AppState {
    var currentUser: UserProfile?
    var settings: UserSettings = .default
    var categories: [Category] = []
    var isAuthenticated = true
    var isCheckingSession = false
    var isBiometricLocked = false
    var selectedTab: MainTab = .dashboard
    var dataRefreshTrigger = UUID()
    var budgetWarningMessage: String?
    var isPrivacyModeEnabled: Bool = AppPreferences.privacyModeEnabled
    var appearanceMode: AppAppearanceMode = AppPreferences.appearanceMode

    private let faceIdLocalKey = "moneymind_face_id_enabled"

    init() {
        let auth = LocalFinanceStore.shared.ensureDefaultLocalAccount()
        self.currentUser = auth.user
        self.settings = auth.settings
        self.categories = (try? LocalFinanceStore.shared.fetchCategories(type: nil)) ?? []
        self.isAuthenticated = true
        self.isCheckingSession = false
        self.isPrivacyModeEnabled = AppPreferences.privacyModeEnabled
        self.appearanceMode = AppPreferences.appearanceMode
        UserDefaults.standard.set(auth.settings.faceIdEnabled, forKey: faceIdLocalKey)
        if auth.settings.faceIdEnabled && BiometricAuthManager.shared.isBiometricAvailable {
            self.isBiometricLocked = true
        }
        let initialMode = self.appearanceMode
        DispatchQueue.main.async {
            initialMode.applyToActiveWindows(animated: false)
        }
    }

    func togglePrivacyMode() {
        AppPreferences.triggerImpact(.light)
        isPrivacyModeEnabled.toggle()
        AppPreferences.privacyModeEnabled = isPrivacyModeEnabled
    }

    func setPrivacyMode(_ enabled: Bool) {
        isPrivacyModeEnabled = enabled
        AppPreferences.privacyModeEnabled = enabled
    }

    func setAppearanceMode(_ mode: AppAppearanceMode) {
        AppPreferences.triggerImpact(.light)
        appearanceMode = mode
        AppPreferences.appearanceMode = mode
        mode.applyToActiveWindows(animated: true)
    }

    func bootstrap() async {
        let auth = LocalFinanceStore.shared.ensureDefaultLocalAccount()
        self.currentUser = auth.user
        self.settings = auth.settings
        self.categories = (try? LocalFinanceStore.shared.fetchCategories(type: nil)) ?? []
        self.isAuthenticated = true
        self.isCheckingSession = false
    }

    func handleAuthSuccess(_ response: AuthResponse) async {
        self.currentUser = response.user
        self.settings = response.settings
        self.isAuthenticated = true
        self.isBiometricLocked = false
        await reloadCategories()
        notifyDataChanged()
    }

    func reloadCategories() async {
        if let fetched = try? await CategoryService.shared.fetchCategories() {
            self.categories = fetched
        }
    }

    func notifyDataChanged() {
        dataRefreshTrigger = UUID()
    }

    /// Checks whether current weekly or monthly spending exceeded the user's configured limit
    /// and surfaces an immediate warning alert + haptic feedback.
    func checkBudgetLimitWarning() {
        let status = LocalFinanceStore.shared.fetchBudgetStatus()
        if let msg = status.warningMessage(numberFormat: settings.displayNumberFormat) {
            AppPreferences.triggerWarning()
            budgetWarningMessage = msg
        }
    }

    func lockIfBiometricEnabled() {
        if isAuthenticated && settings.faceIdEnabled && BiometricAuthManager.shared.isBiometricAvailable {
            isBiometricLocked = true
        }
    }

    func unlockWithBiometrics() async -> Bool {
        let result = await BiometricAuthManager.shared.authenticate()
        switch result {
        case .success(let ok) where ok:
            isBiometricLocked = false
            return true
        default:
            return false
        }
    }

    func signOut() async {
        await bootstrap()
    }
}
