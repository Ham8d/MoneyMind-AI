import Foundation

/// Centralized backend configuration.
/// Security: NO OpenAI API keys or database credentials ever exist inside the iOS app.
enum APIConfig {
    private static let customURLKey = "moneymind_api_base_url"

    /// Default URL reads from Info.plist (`API_BASE_URL`) and falls back to local dev server.
    /// In production, configure an HTTPS backend URL (e.g. https://api.moneymind.yourdomain.com).
    static var baseURLString: String {
        get {
            if let override = UserDefaults.standard.string(forKey: customURLKey), !override.isEmpty {
                return override
            }
            if let plistURL = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
               !plistURL.isEmpty {
                return plistURL
            }
            return "http://127.0.0.1:8080"
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                UserDefaults.standard.removeObject(forKey: customURLKey)
            } else {
                let sanitized = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
                UserDefaults.standard.set(sanitized, forKey: customURLKey)
            }
        }
    }

    static var baseURL: URL {
        URL(string: baseURLString) ?? URL(string: "http://127.0.0.1:8080")!
    }
}
