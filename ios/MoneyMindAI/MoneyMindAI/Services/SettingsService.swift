import Foundation

final class SettingsService {
    static let shared = SettingsService()
    private init() {}

    private struct UpdateSettingsPayload: Encodable {
        let defaultCurrency: String?
        let language: String?
        let dialect: String?
        let numberFormat: String?
        let faceIdEnabled: Bool?
    }

    func fetchSettings() async throws -> UserSettings {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.fetchSettings() }
        }
        let response: SettingsResponse = try await APIClient.shared.request(path: APIEndpoints.settings)
        return response.settings
    }

    func updateSettings(
        defaultCurrency: String? = nil,
        language: String? = nil,
        dialect: String? = nil,
        numberFormat: String? = nil,
        faceIdEnabled: Bool? = nil
    ) async throws -> UserSettings {
        if APIConfig.isLocalMode {
            return try await MainActor.run {
                try LocalFinanceStore.shared.updateSettings(
                    defaultCurrency: defaultCurrency,
                    language: language,
                    dialect: dialect,
                    numberFormat: numberFormat,
                    faceIdEnabled: faceIdEnabled
                )
            }
        }
        let response: SettingsResponse = try await APIClient.shared.request(
            path: APIEndpoints.settings,
            method: "PATCH",
            body: UpdateSettingsPayload(
                defaultCurrency: defaultCurrency,
                language: language,
                dialect: dialect,
                numberFormat: numberFormat,
                faceIdEnabled: faceIdEnabled
            )
        )
        return response.settings
    }
}
