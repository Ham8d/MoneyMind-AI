import Foundation

enum APIEndpoints {
    // Auth & Account
    static let register = "/api/v1/auth/register"
    static let login = "/api/v1/auth/login"
    static let refresh = "/api/v1/auth/refresh"
    static let logout = "/api/v1/auth/logout"
    static let me = "/api/v1/auth/me"
    static let clearData = "/api/v1/account/data"
    static let deleteAccount = "/api/v1/account"

    // Transactions & Categories
    static let transactions = "/api/v1/transactions"
    static func transaction(_ id: String) -> String { "/api/v1/transactions/\(id)" }
    static let categories = "/api/v1/categories"
    static func category(_ id: String) -> String { "/api/v1/categories/\(id)" }

    // Analytics
    static let dashboard = "/api/v1/analytics/dashboard"
    static let analyticsSummary = "/api/v1/analytics/summary"

    // Voice AI
    static let voiceTranscribe = "/api/v1/voice/transcribe"
    static let voiceParseText = "/api/v1/voice/parse-text"
    static func voiceClarify(_ id: String) -> String { "/api/v1/voice/sessions/\(id)/clarify" }
    static func voiceConfirm(_ id: String) -> String { "/api/v1/voice/sessions/\(id)/confirm" }
    static func voiceSession(_ id: String) -> String { "/api/v1/voice/sessions/\(id)" }

    // AI Assistant & Financial Memories
    static let assistantMessages = "/api/v1/assistant/messages"
    static let memories = "/api/v1/memories"
    static func memory(_ id: String) -> String { "/api/v1/memories/\(id)" }

    // Settings
    static let settings = "/api/v1/settings"
}
