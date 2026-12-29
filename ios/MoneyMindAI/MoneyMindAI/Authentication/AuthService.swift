import Foundation

final class AuthService {
    static let shared = AuthService()
    private init() {}

    private struct RegisterPayload: Encodable {
        let fullName: String
        let email: String
        let password: String
        let defaultCurrency: String
        let deviceName: String
    }

    private struct LoginPayload: Encodable {
        let email: String
        let password: String
        let deviceName: String
    }

    private struct LogoutPayload: Encodable {
        let refreshToken: String?
    }

    func register(fullName: String, email: String, password: String, currency: String = "IQD") async throws -> AuthResponse {
        if APIConfig.isLocalMode {
            return try await MainActor.run {
                try LocalFinanceStore.shared.register(fullName: fullName, email: email, password: password, currency: currency)
            }
        }

        let response: AuthResponse = try await APIClient.shared.request(
            path: APIEndpoints.register,
            method: "POST",
            body: RegisterPayload(
                fullName: fullName,
                email: email,
                password: password,
                defaultCurrency: currency,
                deviceName: "iPhone"
            ),
            requiresAuth: false
        )
        KeychainManager.shared.saveTokens(
            accessToken: response.accessToken,
            refreshToken: response.refreshToken
        )
        return response
    }

    func login(email: String, password: String) async throws -> AuthResponse {
        if APIConfig.isLocalMode {
            return try await MainActor.run {
                try LocalFinanceStore.shared.login(email: email, password: password)
            }
        }

        let response: AuthResponse = try await APIClient.shared.request(
            path: APIEndpoints.login,
            method: "POST",
            body: LoginPayload(email: email, password: password, deviceName: "iPhone"),
            requiresAuth: false
        )
        KeychainManager.shared.saveTokens(
            accessToken: response.accessToken,
            refreshToken: response.refreshToken
        )
        return response
    }

    func fetchProfile() async throws -> UserProfile {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.fetchProfile() }
        }
        let response: UserProfileResponse = try await APIClient.shared.request(path: APIEndpoints.me)
        return response.user
    }

    func logout() async {
        if APIConfig.isLocalMode {
            await MainActor.run { LocalFinanceStore.shared.logout() }
            return
        }
        let refreshToken = KeychainManager.shared.getRefreshToken()
        let _: SuccessResponse? = try? await APIClient.shared.request(
            path: APIEndpoints.logout,
            method: "POST",
            body: LogoutPayload(refreshToken: refreshToken)
        )
        KeychainManager.shared.clearTokens()
    }

    func clearAllFinancialData() async throws {
        if APIConfig.isLocalMode {
            try await MainActor.run { try LocalFinanceStore.shared.clearAllFinancialData() }
            return
        }
        let _: SuccessResponse = try await APIClient.shared.request(
            path: APIEndpoints.clearData,
            method: "DELETE"
        )
    }

    func deleteAccount() async throws {
        if APIConfig.isLocalMode {
            try await MainActor.run { try LocalFinanceStore.shared.deleteAccount() }
            return
        }
        let _: SuccessResponse = try await APIClient.shared.request(
            path: APIEndpoints.deleteAccount,
            method: "DELETE"
        )
        KeychainManager.shared.clearTokens()
    }
}
