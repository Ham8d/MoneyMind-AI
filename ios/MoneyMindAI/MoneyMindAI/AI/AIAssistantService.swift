import Foundation

final class AIAssistantService {
    static let shared = AIAssistantService()
    private init() {}

    private struct MessagePayload: Encodable {
        let message: String
    }

    func fetchMessages(limit: Int = 50) async throws -> [AssistantMessage] {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.fetchMessages() }
        }
        let response: AssistantHistoryResponse = try await APIClient.shared.request(
            path: APIEndpoints.assistantMessages,
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        return response.items
    }

    func sendMessage(_ text: String) async throws -> SendAssistantMessageResponse {
        if APIConfig.isLocalMode {
            if DirectOpenAIService.shared.isConfigured {
                let context = try await MainActor.run {
                    try LocalFinanceStore.shared.prepareOpenAIAssistantContext(for: text)
                }
                let reply: String
                if let learned = context.learnedConfirmation {
                    reply = learned
                } else {
                    reply = try await DirectOpenAIService.shared.generateAssistantReply(
                        question: text,
                        metrics: context.metrics,
                        topCategories: context.topCategories,
                        recentHistory: context.recentHistory
                    )
                }
                return try await MainActor.run {
                    try LocalFinanceStore.shared.saveExternalAssistantExchange(
                        question: text,
                        reply: reply,
                        metrics: context.metrics
                    )
                }
            }
            return try await MainActor.run { try LocalFinanceStore.shared.sendAssistantMessage(text) }
        }
        return try await APIClient.shared.request(
            path: APIEndpoints.assistantMessages,
            method: "POST",
            body: MessagePayload(message: text)
        )
    }

    func clearHistory() async throws {
        if APIConfig.isLocalMode {
            try await MainActor.run { try LocalFinanceStore.shared.clearMessages() }
            return
        }
        let _: SuccessResponse = try await APIClient.shared.request(
            path: APIEndpoints.assistantMessages,
            method: "DELETE"
        )
    }
}
