import Foundation

/// Orchestrates voice transcription & structured financial extraction.
/// Uses OpenAI Whisper + GPT when the user configures their Keychain API key in Settings,
/// with automatic seamless fallback to Apple Speech + IraqiArabicFinancialParser.
final class VoiceProcessingService {
    static let shared = VoiceProcessingService()
    private init() {}

    func uploadAndProcessAudio(fileURL: URL, durationSeconds: Double) async throws -> VoiceSession {
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let transcript: String
        if DirectOpenAIService.shared.shouldUseWhisper {
            do {
                transcript = try await DirectOpenAIService.shared.transcribeAudio(fileURL: fileURL)
            } catch {
                // Graceful fallback to on-device Apple Speech if offline or Whisper fails
                transcript = try await AppleSpeechRecognizer.shared.transcribeAudioFile(at: fileURL)
            }
        } else {
            transcript = try await AppleSpeechRecognizer.shared.transcribeAudioFile(at: fileURL)
        }

        return try await extractAndStore(transcript: transcript, durationSeconds: durationSeconds)
    }

    func parseTranscriptText(_ transcript: String) async throws -> VoiceSession {
        try await extractAndStore(transcript: transcript, durationSeconds: nil)
    }

    func clarifySession(sessionId: String, clarification: String) async throws -> VoiceSession {
        let trimmed = clarification.trimmingCharacters(in: .whitespacesAndNewlines)
        if DirectOpenAIService.shared.isConfigured {
            do {
                let (oldTranscript, ctx) = try await MainActor.run {
                    let old = try LocalFinanceStore.shared.fetchVoiceSessionTranscript(sessionId: sessionId)
                    let context = try LocalFinanceStore.shared.fetchExtractionContext()
                    return (old, context)
                }
                let combined = "\(oldTranscript) \(trimmed)"
                let aiResult = try await DirectOpenAIService.shared.extractTransactions(
                    transcript: combined,
                    defaultCurrency: ctx.defaultCurrency,
                    categories: ctx.categories,
                    memories: ctx.memories
                )
                return try await MainActor.run {
                    try LocalFinanceStore.shared.updateExternalVoiceSession(
                        sessionId: sessionId,
                        transcript: combined,
                        drafts: aiResult.drafts,
                        needsClarification: aiResult.needsClarification,
                        clarificationQuestion: aiResult.clarificationQuestion
                    )
                }
            } catch {
                // Fall back to local Iraqi parser if OpenAI request fails
            }
        }

        return try await MainActor.run {
            try LocalFinanceStore.shared.clarifySession(sessionId: sessionId, clarification: trimmed)
        }
    }

    func confirmSession(sessionId: String, items: [ApprovedDraftItemPayload]) async throws -> ConfirmVoiceSessionResponse {
        try await MainActor.run {
            try LocalFinanceStore.shared.confirmVoiceSession(sessionId: sessionId, items: items)
        }
    }

    func cancelSession(sessionId: String) async {
        await MainActor.run {
            LocalFinanceStore.shared.cancelVoiceSession(sessionId: sessionId)
        }
    }

    private func extractAndStore(transcript: String, durationSeconds: Double?) async throws -> VoiceSession {
        let cleanTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)

        if DirectOpenAIService.shared.isConfigured {
            do {
                let ctx = try await MainActor.run {
                    try LocalFinanceStore.shared.fetchExtractionContext()
                }
                let aiResult = try await DirectOpenAIService.shared.extractTransactions(
                    transcript: cleanTranscript,
                    defaultCurrency: ctx.defaultCurrency,
                    categories: ctx.categories,
                    memories: ctx.memories
                )
                return try await MainActor.run {
                    try LocalFinanceStore.shared.storeExternalVoiceSession(
                        transcript: cleanTranscript,
                        drafts: aiResult.drafts,
                        needsClarification: aiResult.needsClarification,
                        clarificationQuestion: aiResult.clarificationQuestion,
                        durationSeconds: durationSeconds
                    )
                }
            } catch {
                // Graceful fallback to local Iraqi parser
            }
        }

        return try await MainActor.run {
            try LocalFinanceStore.shared.parseTranscript(cleanTranscript, durationSeconds: durationSeconds)
        }
    }
}
