import Foundation

final class AIAssistantService {
    static let shared = AIAssistantService()
    private init() {}

    private struct MessagePayload: Encodable {
        let message: String
    }

    func fetchMessages(limit: Int = 50) async throws -> [AssistantMessage] {
        let response: AssistantHistoryResponse = try await APIClient.shared.request(
            path: APIEndpoints.assistantMessages,
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        return response.items
    }

    func sendMessage(_ text: String) async throws -> SendAssistantMessageResponse {
        try await APIClient.shared.request(
            path: APIEndpoints.assistantMessages,
            method: "POST",
            body: MessagePayload(message: text)
        )
    }

    func clearHistory() async throws {
        let _: SuccessResponse = try await APIClient.shared.request(
            path: APIEndpoints.assistantMessages,
            method: "DELETE"
        )
    }
}
