import Foundation
import Observation

enum MainTab: Int, CaseIterable, Identifiable {
    case dashboard = 0
    case transactions = 1
    case voice = 2
    case analytics = 3
    case assistant = 4
    case settings = 5

    var id: Int { rawValue }
}

/// Global observable session & app state coordinating auth, Face ID lock,
/// settings, categories, and cross-tab financial data refreshes.
@MainActor
@Observable
final class AppState {
    var currentUser: UserProfile?
    var settings: UserSettings = .default
    var categories: [Category] = []
    var isAuthenticated = false
    var isCheckingSession = true
    var isBiometricLocked = false
    var selectedTab: MainTab = .dashboard
    var dataRefreshTrigger = UUID()

    private let faceIdLocalKey = "moneymind_face_id_enabled"

    func bootstrap() async {
        isCheckingSession = true
        defer { isCheckingSession = false }

        if APIConfig.isLocalMode {
            let auth = LocalFinanceStore.shared.ensureDefaultLocalAccount()
            self.currentUser = auth.user
            self.settings = auth.settings
            self.categories = (try? LocalFinanceStore.shared.fetchCategories(type: nil)) ?? []
            self.isAuthenticated = true
            UserDefaults.standard.set(auth.settings.faceIdEnabled, forKey: faceIdLocalKey)
            if auth.settings.faceIdEnabled && BiometricAuthManager.shared.isBiometricAvailable {
                self.isBiometricLocked = true
            }
            return
        }

        guard KeychainManager.shared.getAccessToken() != nil else {
            isAuthenticated = false
            return
        }

        do {
            async let profileTask = AuthService.shared.fetchProfile()
            async let settingsTask = SettingsService.shared.fetchSettings()
            async let categoriesTask = CategoryService.shared.fetchCategories()

            let (profile, fetchedSettings, fetchedCategories) = try await (profileTask, settingsTask, categoriesTask)
            self.currentUser = profile
            self.settings = fetchedSettings
            self.categories = fetchedCategories
            self.isAuthenticated = true

            UserDefaults.standard.set(fetchedSettings.faceIdEnabled, forKey: faceIdLocalKey)
            if fetchedSettings.faceIdEnabled && BiometricAuthManager.shared.isBiometricAvailable {
                self.isBiometricLocked = true
            }
        } catch {
            KeychainManager.shared.clearTokens()
            self.isAuthenticated = false
            self.currentUser = nil
        }
    }

    func handleAuthSuccess(_ response: AuthResponse) async {
        self.currentUser = response.user
        self.settings = response.settings
        self.isAuthenticated = true
        self.isBiometricLocked = false
        UserDefaults.standard.set(response.settings.faceIdEnabled, forKey: faceIdLocalKey)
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
        await AuthService.shared.logout()
        currentUser = nil
        categories = []
        settings = .default
        isAuthenticated = false
        isBiometricLocked = false
        selectedTab = .dashboard
        UserDefaults.standard.removeObject(forKey: faceIdLocalKey)
    }
}
