import Foundation

struct UserProfile: Codable, Identifiable, Equatable {
    let id: String
    let fullName: String
    let email: String
    let createdAt: String
}

struct UserSettings: Codable, Equatable {
    var defaultCurrency: String
    var language: String
    var dialect: String
    var numberFormat: String
    var faceIdEnabled: Bool

    var displayNumberFormat: NumberDisplayFormat {
        NumberDisplayFormat(rawValue: numberFormat) ?? .western
    }

    static let `default` = UserSettings(
        defaultCurrency: "IQD",
        language: "ar",
        dialect: "ar-IQ",
        numberFormat: "western",
        faceIdEnabled: false
    )
}

struct AuthResponse: Codable {
    let user: UserProfile
    let accessToken: String
    let refreshToken: String
    let settings: UserSettings
}

struct RefreshTokenResponse: Codable {
    let accessToken: String
    let refreshToken: String
}

struct UserProfileResponse: Codable {
    let user: UserProfile
}

struct SettingsResponse: Codable {
    let settings: UserSettings
}
