import Foundation
import Security

/// Stores sensitive session tokens securely in iOS Keychain
/// with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
final class KeychainManager {
    static let shared = KeychainManager()

    private let service = "com.moneymind.ai.keychain"
    private let accessTokenKey = "access_token"
    private let refreshTokenKey = "refresh_token"
    private let openAIAPIKeyAccount = "user_openai_api_key"

    private init() {}

    func saveTokens(accessToken: String, refreshToken: String) {
        save(accessToken, forKey: accessTokenKey)
        save(refreshToken, forKey: refreshTokenKey)
    }

    func getAccessToken() -> String? {
        read(forKey: accessTokenKey)
    }

    func getRefreshToken() -> String? {
        read(forKey: refreshTokenKey)
    }

    func clearTokens() {
        delete(forKey: accessTokenKey)
        delete(forKey: refreshTokenKey)
    }

    func saveOpenAIKey(_ apiKey: String) {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            delete(forKey: openAIAPIKeyAccount)
        } else {
            save(trimmed, forKey: openAIAPIKeyAccount)
        }
    }

    func getOpenAIKey() -> String? {
        let val = read(forKey: openAIAPIKeyAccount)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (val?.isEmpty == false) ? val : nil
    }

    func clearOpenAIKey() {
        delete(forKey: openAIAPIKeyAccount)
    }

    private func save(_ value: String, forKey key: String) {
        guard let data = value.data(using: .utf8) else { return }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        SecItemDelete(query as CFDictionary)

        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        SecItemAdd(attributes as CFDictionary, nil)
    }

    private func read(forKey key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private func delete(forKey key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}
