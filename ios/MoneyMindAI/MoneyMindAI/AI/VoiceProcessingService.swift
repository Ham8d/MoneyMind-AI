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
        let response: VoiceSessionResponse = try await APIClient.shared.uploadAudio(
            path: APIEndpoints.voiceTranscribe,
            audioFileURL: fileURL,
            durationSeconds: durationSeconds
        )
        return response.session
    }

    func parseTranscriptText(_ transcript: String) async throws -> VoiceSession {
        let response: VoiceSessionResponse = try await APIClient.shared.request(
            path: APIEndpoints.voiceParseText,
            method: "POST",
            body: ParseTextPayload(transcript: transcript)
        )
        return response.session
    }

    func clarifySession(sessionId: String, clarification: String) async throws -> VoiceSession {
        let response: VoiceSessionResponse = try await APIClient.shared.request(
            path: APIEndpoints.voiceClarify(sessionId),
            method: "POST",
            body: ClarifyPayload(clarification: clarification)
        )
        return response.session
    }

    func confirmSession(sessionId: String, items: [ApprovedDraftItemPayload]) async throws -> ConfirmVoiceSessionResponse {
        try await APIClient.shared.request(
            path: APIEndpoints.voiceConfirm(sessionId),
            method: "POST",
            body: ConfirmVoiceSessionPayload(items: items)
        )
    }

    func cancelSession(sessionId: String) async {
        let _: SuccessResponse? = try? await APIClient.shared.request(
            path: APIEndpoints.voiceSession(sessionId),
            method: "DELETE"
        )
    }
}
