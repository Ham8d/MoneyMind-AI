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
}
