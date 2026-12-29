import Foundation

final class VoiceProcessingService {
    static let shared = VoiceProcessingService()
    private init() {}

    private struct ParseTextPayload: Encodable {
        let transcript: String
    }

    private struct ClarifyPayload: Encodable {
        let clarification: String
    }

    func uploadAndProcessAudio(fileURL: URL, durationSeconds: Double) async throws -> VoiceSession {
        defer { try? FileManager.default.removeItem(at: fileURL) }

        if APIConfig.isLocalMode {
            // If user configured their personal OpenAI key in Keychain -> use real OpenAI Whisper + GPT-4o-mini!
            if DirectOpenAIService.shared.isConfigured {
                let transcript = try await DirectOpenAIService.shared.transcribeAudio(fileURL: fileURL)
                return try await extractWithDirectOpenAI(transcript: transcript, durationSeconds: durationSeconds)
            }

            let transcript = try await AppleSpeechRecognizer.shared.transcribeAudioFile(at: fileURL)
            return try await MainActor.run {
                try LocalFinanceStore.shared.parseTranscript(transcript, durationSeconds: durationSeconds)
            }
        }

        let response: VoiceSessionResponse = try await APIClient.shared.uploadAudio(
            path: APIEndpoints.voiceTranscribe,
            audioFileURL: fileURL,
            durationSeconds: durationSeconds
        )
        return response.session
    }

    func parseTranscriptText(_ transcript: String) async throws -> VoiceSession {
        if APIConfig.isLocalMode {
            if DirectOpenAIService.shared.isConfigured {
                return try await extractWithDirectOpenAI(transcript: transcript, durationSeconds: nil)
            }
            return try await MainActor.run {
                try LocalFinanceStore.shared.parseTranscript(transcript)
            }
        }
        let response: VoiceSessionResponse = try await APIClient.shared.request(
            path: APIEndpoints.voiceParseText,
            method: "POST",
            body: ParseTextPayload(transcript: transcript)
        )
        return response.session
    }

    func clarifySession(sessionId: String, clarification: String) async throws -> VoiceSession {
        if APIConfig.isLocalMode {
            if DirectOpenAIService.shared.isConfigured {
                let (oldTranscript, settings, categories, memories) = try await MainActor.run {
                    (
                        try LocalFinanceStore.shared.fetchVoiceSessionTranscript(sessionId: sessionId),
                        try LocalFinanceStore.shared.fetchSettings(),
                        try LocalFinanceStore.shared.fetchCategories(type: nil),
                        try LocalFinanceStore.shared.fetchMemories()
                    )
                }
                let combined = "\(oldTranscript) (\(clarification.trimmingCharacters(in: .whitespacesAndNewlines)))"
                let extracted = try await DirectOpenAIService.shared.extractTransactions(
                    transcript: combined,
                    defaultCurrency: settings.defaultCurrency,
                    categories: categories,
                    memories: memories
                )
                return try await MainActor.run {
                    try LocalFinanceStore.shared.updateExternalVoiceSession(
                        sessionId: sessionId,
                        transcript: combined,
                        drafts: extracted.drafts,
                        needsClarification: extracted.needsClarification,
                        clarificationQuestion: extracted.clarificationQuestion
                    )
                }
            }
            return try await MainActor.run {
                try LocalFinanceStore.shared.clarifySession(sessionId: sessionId, clarification: clarification)
            }
        }
        let response: VoiceSessionResponse = try await APIClient.shared.request(
            path: APIEndpoints.voiceClarify(sessionId),
            method: "POST",
            body: ClarifyPayload(clarification: clarification)
        )
        return response.session
    }

    func confirmSession(sessionId: String, items: [ApprovedDraftItemPayload]) async throws -> ConfirmVoiceSessionResponse {
        if APIConfig.isLocalMode {
            return try await MainActor.run {
                try LocalFinanceStore.shared.confirmVoiceSession(sessionId: sessionId, items: items)
            }
        }
        return try await APIClient.shared.request(
            path: APIEndpoints.voiceConfirm(sessionId),
            method: "POST",
            body: ConfirmVoiceSessionPayload(items: items)
        )
    }

    func cancelSession(sessionId: String) async {
        if APIConfig.isLocalMode {
            await MainActor.run { LocalFinanceStore.shared.cancelVoiceSession(sessionId: sessionId) }
            return
        }
        let _: SuccessResponse? = try? await APIClient.shared.request(
            path: APIEndpoints.voiceSession(sessionId),
            method: "DELETE"
        )
    }

    private func extractWithDirectOpenAI(transcript: String, durationSeconds: Double?) async throws -> VoiceSession {
        let (settings, categories, memories) = try await MainActor.run {
            (
                try LocalFinanceStore.shared.fetchSettings(),
                try LocalFinanceStore.shared.fetchCategories(type: nil),
                try LocalFinanceStore.shared.fetchMemories()
            )
        }
        let extracted = try await DirectOpenAIService.shared.extractTransactions(
            transcript: transcript,
            defaultCurrency: settings.defaultCurrency,
            categories: categories,
            memories: memories
        )
        return try await MainActor.run {
            try LocalFinanceStore.shared.storeExternalVoiceSession(
                transcript: transcript,
                drafts: extracted.drafts,
                needsClarification: extracted.needsClarification,
                clarificationQuestion: extracted.clarificationQuestion,
                durationSeconds: durationSeconds
            )
        }
    }
}
