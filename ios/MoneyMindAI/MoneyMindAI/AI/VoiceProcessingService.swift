import Foundation

/// Pure on-device Apple Speech + Iraqi Arabic Financial NLP service (no OpenAI required).
final class VoiceProcessingService {
    static let shared = VoiceProcessingService()
    private init() {}

    func uploadAndProcessAudio(fileURL: URL, durationSeconds: Double) async throws -> VoiceSession {
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let transcript = try await AppleSpeechRecognizer.shared.transcribeAudioFile(at: fileURL)
        return try await MainActor.run {
            try LocalFinanceStore.shared.parseTranscript(transcript, durationSeconds: durationSeconds)
        }
    }

    func parseTranscriptText(_ transcript: String) async throws -> VoiceSession {
        try await MainActor.run {
            try LocalFinanceStore.shared.parseTranscript(transcript)
        }
    }

    func clarifySession(sessionId: String, clarification: String) async throws -> VoiceSession {
        try await MainActor.run {
            try LocalFinanceStore.shared.clarifySession(sessionId: sessionId, clarification: clarification)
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
}
