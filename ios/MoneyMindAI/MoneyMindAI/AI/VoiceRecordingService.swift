import AVFoundation
import Foundation
import Observation

/// Records high-clarity AAC/M4A voice notes via AVAudioRecorder with live power metering
/// to drive the fluid iOS 27 Voice Orb animation safely without session crashes.
@MainActor
@Observable
final class VoiceRecordingService: NSObject {
    private(set) var isRecording = false
    private(set) var normalizedPower: Float = 0.0
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var lastRecordedFileURL: URL?

    private var audioRecorder: AVAudioRecorder?
    private var meteringTimer: Timer?
    private var startTime: Date?

    func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func startRecording() async throws {
        if isRecording {
            cancelRecording()
        }

        let granted = await requestMicrophonePermission()
        guard granted else {
            throw NSError(
                domain: "MoneyMindAudio",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "يرجى السماح بالوصول إلى الميكروفون من إعدادات الآيفون ← MoneyMind AI."]
            )
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try session.setActive(true)

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("moneymind_\(UUID().uuidString).m4a")

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
        recorder.isMeteringEnabled = true
        guard recorder.prepareToRecord(), recorder.record() else {
            throw NSError(
                domain: "MoneyMindAudio",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "تعذر بدء التسجيل الصوتي، يرجى المحاولة مرة أخرى."]
            )
        }

        self.audioRecorder = recorder
        self.lastRecordedFileURL = fileURL
        self.startTime = Date()
        self.elapsedSeconds = 0
        self.normalizedPower = 0
        self.isRecording = true

        startMeteringTimer()
    }

    func stopRecording() -> (url: URL, duration: TimeInterval)? {
        meteringTimer?.invalidate()
        meteringTimer = nil

        guard let recorder = audioRecorder else {
            isRecording = false
            normalizedPower = 0
            return nil
        }
        let duration = max(elapsedSeconds, recorder.currentTime)
        recorder.stop()
        audioRecorder = nil
        isRecording = false
        normalizedPower = 0

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        guard let fileURL = lastRecordedFileURL,
              FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        return (fileURL, duration)
    }

    func cancelRecording() {
        let result = stopRecording()
        if let url = result?.url {
            try? FileManager.default.removeItem(at: url)
        }
        lastRecordedFileURL = nil
    }

    private func startMeteringTimer() {
        meteringTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let recorder = self.audioRecorder, recorder.isRecording else { return }
                recorder.updateMeters()
                let db = recorder.averagePower(forChannel: 0)
                let clamped = max(-55.0, min(0.0, db))
                self.normalizedPower = (clamped + 55.0) / 55.0
                if let start = self.startTime {
                    self.elapsedSeconds = Date().timeIntervalSince(start)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        meteringTimer = timer
    }
}
