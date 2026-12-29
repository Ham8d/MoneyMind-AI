import Foundation
import Speech

/// Thread-safe, crash-proof on-device Arabic & Iraqi speech-to-text recognizer using Apple Speech.
/// Properly retains the recognizer and task, guards continuation with NSLock,
/// falls back to the best partial transcript, and enforces a timeout so it never hangs.
final class AppleSpeechRecognizer {
    static let shared = AppleSpeechRecognizer()

    private let lock = NSLock()
    private var activeRecognizer: SFSpeechRecognizer?
    private var activeTask: SFSpeechRecognitionTask?

    private init() {}

    func requestAuthorization() async -> Bool {
        let current = SFSpeechRecognizer.authorizationStatus()
        if current == .authorized { return true }
        if current == .denied || current == .restricted { return false }

        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    func cancelActiveRecognition() {
        lock.lock()
        let task = activeTask
        activeTask = nil
        activeRecognizer = nil
        lock.unlock()
        task?.cancel()
    }

    func transcribeAudioFile(at url: URL) async throws -> String {
        let authorized = await requestAuthorization()
        guard authorized else {
            throw NSError(
                domain: "MoneyMindSpeech",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "يرجى تفعيل صلاحية «التعرف على الكلام» من إعدادات الآيفون ← MoneyMind AI."]
            )
        }

        // Prefer Iraqi Arabic, gracefully fall back to Saudi/Standard Arabic
        let candidateLocales = ["ar-IQ", "ar-SA", "ar-AE", "ar"]
        var chosenRecognizer: SFSpeechRecognizer?
        for id in candidateLocales {
            if let rec = SFSpeechRecognizer(locale: Locale(identifier: id)), rec.isAvailable {
                chosenRecognizer = rec
                break
            }
        }

        guard let recognizer = chosenRecognizer else {
            throw NSError(
                domain: "MoneyMindSpeech",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "التعرف على الكلام باللغة العربية غير متاح حالياً على الجهاز. تأكد من تفعيل الإملاء (Dictation) أو استخدم الإدخال الكتابي/اليدوي."]
            )
        }

        cancelActiveRecognition()

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = false
        request.contextualStrings = [
            "دينار", "ألف", "آلاف", "ألفين", "خمسة آلاف", "عشرة آلاف",
            "خمسة وعشرين ألف", "خمسين ألف", "مية ألف", "ميتين ألف",
            "ربع مليون", "نص مليون", "مليون", "مليون ونص", "مليون ونصف",
            "ورقة", "ورقتين", "نص ورقة", "شدة", "دولار",
            "صرفت", "دفعت", "اشتريت", "شريت", "انطيت", "سددت", "حولت", "كلفني",
            "استلمت", "قبضت", "راتبي", "من العمل", "من الشغل",
            "بنزين", "غداء", "عشاء", "فطور", "ريوك", "مطعم", "كافيه", "قهوة",
            "ملابس", "هدوم", "مسواك", "سوبرماركت", "مولدة", "فاتورة", "ايجار",
            "كروة", "تكسي", "صيدلية", "دواء", "انترنت", "رصيد", "سجل"
        ]

        return try await withCheckedThrowingContinuation { continuation in
            let stateLock = NSLock()
            var hasResumed = false
            var bestPartial = ""

            func finish(with result: Result<String, Error>) {
                stateLock.lock()
                if hasResumed {
                    stateLock.unlock()
                    return
                }
                hasResumed = true
                stateLock.unlock()

                self.lock.lock()
                self.activeTask?.cancel()
                self.activeTask = nil
                self.activeRecognizer = nil
                self.lock.unlock()

                continuation.resume(with: result)
            }

            let task = recognizer.recognitionTask(with: request) { result, error in
                if let result {
                    let formatted = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !formatted.isEmpty {
                        stateLock.lock()
                        bestPartial = formatted
                        stateLock.unlock()
                    }
                    if result.isFinal {
                        if !formatted.isEmpty {
                            finish(with: .success(formatted))
                        } else {
                            finish(with: .failure(NSError(
                                domain: "MoneyMindSpeech",
                                code: 4,
                                userInfo: [NSLocalizedDescriptionKey: "لم يتم سماع كلام واضح، تحدث بصوت أوضح وحاول مجدداً."]
                            )))
                        }
                        return
                    }
                }

                if let error {
                    stateLock.lock()
                    let fallback = bestPartial
                    stateLock.unlock()

                    if !fallback.isEmpty {
                        finish(with: .success(fallback))
                    } else {
                        finish(with: .failure(NSError(
                            domain: "MoneyMindSpeech",
                            code: 3,
                            userInfo: [NSLocalizedDescriptionKey: "تعذر فهم الصوت: \(error.localizedDescription)"]
                        )))
                    }
                }
            }

            self.lock.lock()
            self.activeRecognizer = recognizer
            self.activeTask = task
            self.lock.unlock()

            // Safety timeout (15s) so recognition can never hang forever
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 15.0) {
                stateLock.lock()
                let fallback = bestPartial
                stateLock.unlock()
                if !fallback.isEmpty {
                    finish(with: .success(fallback))
                } else {
                    finish(with: .failure(NSError(
                        domain: "MoneyMindSpeech",
                        code: 5,
                        userInfo: [NSLocalizedDescriptionKey: "انتهت مهلة تحليل الصوت، يرجى المحاولة مرة أخرى."]
                    )))
                }
            }
        }
    }
}
