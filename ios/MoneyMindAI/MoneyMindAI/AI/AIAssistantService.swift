import Foundation

/// AI Financial Assistant backed by 100% programmatically computed user metrics.
/// When OpenAI is configured in Keychain, GPT crafts natural Iraqi/Arabic financial answers
/// strictly grounded in those computed numbers; otherwise uses the verified local engine.
final class AIAssistantService {
    static let shared = AIAssistantService()
    private init() {}

    func fetchMessages(limit: Int = 50) async throws -> [AssistantMessage] {
        try await MainActor.run { try LocalFinanceStore.shared.fetchMessages() }
    }

    func sendMessage(_ text: String) async throws -> SendAssistantMessageResponse {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if DirectOpenAIService.shared.isConfigured {
            let prep = try await MainActor.run {
                try LocalFinanceStore.shared.prepareOpenAIAssistantContext(question: trimmed)
            }

            // If the user explicitly taught a memory rule ("صنف مطعم أبو علي ضمن المطاعم"), save locally right away
            if let learnedReply = prep.learnedMemoryReply {
                return try await MainActor.run {
                    try LocalFinanceStore.shared.saveExternalAssistantExchange(
                        question: trimmed,
                        reply: learnedReply,
                        metrics: prep.metrics,
                        modelName: "memory-learned"
                    )
                }
            }

            do {
                let aiReply = try await DirectOpenAIService.shared.generateAssistantReply(
                    question: trimmed,
                    metrics: prep.metrics,
                    topCategories: prep.topCategories,
                    recentHistory: prep.recentHistory
                )
                return try await MainActor.run {
                    try LocalFinanceStore.shared.saveExternalAssistantExchange(
                        question: trimmed,
                        reply: aiReply,
                        metrics: prep.metrics,
                        modelName: DirectOpenAIService.shared.activeModelName
                    )
                }
            } catch {
                // Seamless fallback to verified local financial engine if OpenAI is unreachable
            }
        }

        return try await MainActor.run {
            try LocalFinanceStore.shared.sendAssistantMessage(trimmed)
        }
    }

    func clearHistory() async throws {
        try await MainActor.run { try LocalFinanceStore.shared.clearMessages() }
    }
}
