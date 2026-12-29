import Foundation
import Speech

/// On-device Arabic & Iraqi speech-to-text transcription using Apple's Speech framework
/// when running in local standalone mode without a remote OpenAI backend server.
final class AppleSpeechRecognizer {
    static let shared = AppleSpeechRecognizer()
    private init() {}

    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    func transcribeAudioFile(at url: URL) async throws -> String {
        let authorized = await requestAuthorization()
        guard authorized else {
            throw NSError(
                domain: "MoneyMindSpeech",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "يرجى السماح بصلاحية «التعرف على الكلام» من إعدادات الآيفون لتحويل الصوت إلى نص."]
            )
        }

        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ar-IQ"))
            ?? SFSpeechRecognizer(locale: Locale(identifier: "ar-SA"))
            ?? SFSpeechRecognizer(locale: Locale(identifier: "ar"))

        guard let recognizer, recognizer.isAvailable else {
            throw NSError(
                domain: "MoneyMindSpeech",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "خدمة التعرف على الكلام باللغة العربية غير متوفرة حالياً، يمكنك الكتابة مباشرة في الحقل أدناه."]
            )
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        request.taskHint = .dictation

        return try await withCheckedThrowingContinuation { continuation in
            var hasResumed = false
            recognizer.recognitionTask(with: request) { result, error in
                if hasResumed { return }

                if let error {
                    hasResumed = true
                    continuation.resume(throwing: NSError(
                        domain: "MoneyMindSpeech",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "تعذر تحويل الصوت إلى نص: \(error.localizedDescription)"]
                    ))
                    return
                }

                if let result, result.isFinal {
                    hasResumed = true
                    let transcript = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if transcript.isEmpty {
                        continuation.resume(throwing: NSError(
                            domain: "MoneyMindSpeech",
                            code: 4,
                            userInfo: [NSLocalizedDescriptionKey: "لم يتم التقاط كلام واضح، يرجى المحاولة مرة أخرى بصوت واضح."]
                        ))
                    } else {
                        continuation.resume(returning: transcript)
                    }
                }
            }
        }
    }
}
