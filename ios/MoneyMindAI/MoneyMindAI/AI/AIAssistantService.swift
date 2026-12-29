import Foundation

/// Local verified financial assistant answering strictly from real computed user data.
final class AIAssistantService {
    static let shared = AIAssistantService()
    private init() {}

    func fetchMessages(limit: Int = 50) async throws -> [AssistantMessage] {
        try await MainActor.run { try LocalFinanceStore.shared.fetchMessages() }
    }

    func sendMessage(_ text: String) async throws -> SendAssistantMessageResponse {
        try await MainActor.run { try LocalFinanceStore.shared.sendAssistantMessage(text) }
    }

    func clearHistory() async throws {
        try await MainActor.run { try LocalFinanceStore.shared.clearMessages() }
    }
}
