import Foundation
import Observation

@MainActor
@Observable
final class AssistantViewModel {
    var messages: [AssistantMessage] = []
    var inputText = ""
    var isLoadingHistory = false
    var isSending = false
    var errorMessage: String?

    let suggestedQuestions: [String] = [
        "كم صرفت هذا الأسبوع؟",
        "شكد صرفت على المطاعم هذا الشهر؟",
        "ما أكثر شيء أصرف عليه؟",
        "قارن مصروفاتي بين هذا الشهر والشهر الماضي",
        "كم مجموع إيراداتي؟"
    ]

    func loadHistory() async {
        isLoadingHistory = messages.isEmpty
        errorMessage = nil
        defer { isLoadingHistory = false }

        do {
            messages = try await AIAssistantService.shared.fetchMessages()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func send(_ customText: String? = nil) async {
        let text = (customText ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }

        if customText == nil {
            inputText = ""
        }
        errorMessage = nil

        // Optimistically display user message immediately
        let tempUser = AssistantMessage(
            id: "temp-\(UUID().uuidString)",
            role: "user",
            content: text,
            computedMetrics: nil,
            createdAt: DateHelpers.toISOString(Date())
        )
        messages.append(tempUser)
        isSending = true
        defer { isSending = false }

        do {
            let response = try await AIAssistantService.shared.sendMessage(text)
            if let idx = messages.firstIndex(where: { $0.id == tempUser.id }) {
                messages[idx] = response.userMessage
            }
            messages.append(response.assistantMessage)
        } catch {
            messages.removeAll { $0.id == tempUser.id }
            errorMessage = error.localizedDescription
        }
    }

    func clearHistory() async {
        do {
            try await AIAssistantService.shared.clearHistory()
            messages = []
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
