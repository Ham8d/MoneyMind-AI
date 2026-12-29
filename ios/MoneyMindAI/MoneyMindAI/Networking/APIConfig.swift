import Foundation

enum AppConnectionMode: String, CaseIterable, Identifiable {
    case local = "local"
    case remoteServer = "remote"

    var id: String { rawValue }

    var titleAr: String {
        switch self {
        case .local: return "تشغيل محلي على الجهاز (فوري)"
        case .remoteServer: return "خادم Backend API (PostgreSQL + OpenAI)"
        }
    }
}

/// Centralized backend & connection mode configuration.
/// Security: NO OpenAI API keys or database credentials ever exist inside the iOS app.
enum APIConfig {
    private static let customURLKey = "moneymind_api_base_url"
    private static let modeKey = "moneymind_connection_mode"

    /// Defaults to `.local` when no remote HTTPS server has been configured yet,
    /// so the app works immediately on a real iPhone without hanging on localhost.
    static var connectionMode: AppConnectionMode {
        get {
            if let raw = UserDefaults.standard.string(forKey: modeKey),
               let mode = AppConnectionMode(rawValue: raw) {
                return mode
            }
            if let override = UserDefaults.standard.string(forKey: customURLKey),
               override.lowercased().hasPrefix("https://") {
                return .remoteServer
            }
            return .local
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: modeKey)
        }
    }

    static var isLocalMode: Bool {
        connectionMode == .local
    }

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
