import Foundation
import Observation
import UIKit

enum VoiceFlowPhase: Equatable {
    case idle
    case listening
    case processing
    case needsClarification
    case reviewing
    case saving
    case saved(count: Int, learnedMemories: Int)
}

@MainActor
@Observable
final class VoiceViewModel {
    let recorder = VoiceRecordingService()

    var phase: VoiceFlowPhase = .idle
    var currentSession: VoiceSession?
    var editableDrafts: [VoiceDraftTransaction] = []
    var clarificationInput = ""
    var quickTextInput = ""
    var showTextInputMode = false
    var errorMessage: String?

    func toggleRecording() async {
        errorMessage = nil
        if recorder.isRecording {
            await finishRecordingAndProcess()
        } else {
            await beginRecording()
        }
    }

    private func beginRecording() async {
        do {
            AppPreferences.triggerImpact(.medium)
            currentSession = nil
            editableDrafts = []
            try await recorder.startRecording()
            phase = .listening
        } catch {
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    private func finishRecordingAndProcess() async {
        AppPreferences.triggerImpact(.light)
        guard let recording = recorder.stopRecording() else {
            phase = .idle
            return
        }

        guard recording.duration >= 0.4 else {
            try? FileManager.default.removeItem(at: recording.url)
            phase = .idle
            errorMessage = "التسجيل قصير جداً، اضغط وتحدث بوضوح عن العملية."
            return
        }

        phase = .processing
        do {
            let session = try await VoiceProcessingService.shared.uploadAndProcessAudio(
                fileURL: recording.url,
                durationSeconds: recording.duration
            )
            applySession(session)
        } catch {
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    func processTypedUtterance() async {
        let trimmed = quickTextInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        errorMessage = nil
        phase = .processing
        do {
            let session = try await VoiceProcessingService.shared.parseTranscriptText(trimmed)
            quickTextInput = ""
            applySession(session)
        } catch {
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    func submitClarification() async {
        guard let session = currentSession else { return }
        let trimmed = clarificationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        errorMessage = nil
        phase = .processing
        do {
            let updated = try await VoiceProcessingService.shared.clarifySession(
                sessionId: session.id,
                clarification: trimmed
            )
            clarificationInput = ""
            applySession(updated)
        } catch {
            phase = .needsClarification
            errorMessage = error.localizedDescription
        }
    }

    func addBlankDraft(currency: String, categories: [Category]) {
        AppPreferences.triggerImpact(.light)
        let defaultCat = categories.first(where: { $0.type == .expense })
        let newDraft = VoiceDraftTransaction(
            tempId: "draft-\(UUID().uuidString.prefix(6))",
            type: .expense,
            amount: nil,
            currency: currency,
            categoryId: defaultCat?.id,
            categoryName: defaultCat?.nameAr ?? "مصروفات أخرى",
            description: "",
            merchantName: nil,
            transactionDate: DateHelpers.toISOString(Date()),
            confidence: 1.0,
            matchedMemoryId: nil
        )
        editableDrafts.append(newDraft)
    }

    func removeDraft(id: String) {
        let remaining = editableDrafts.filter { $0.id != id }
        if remaining.isEmpty {
            cancelCurrentSession()
        } else {
            editableDrafts = remaining
        }
    }

    func confirmAndSaveAll(appState: AppState) async {
        guard let session = currentSession else { return }
        errorMessage = nil

        var payloads: [ApprovedDraftItemPayload] = []
        for draft in editableDrafts {
            guard let amount = draft.amount, amount > 0 else {
                errorMessage = "يرجى إدخال مبلغ صحيح لجميع العمليات قبل الحفظ."
                return
            }
            let cleanDesc = draft.description.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalDesc = cleanDesc.isEmpty
                ? (draft.categoryName.isEmpty ? (draft.type == .income ? "إيراد عام" : "مصروف عام") : draft.categoryName)
                : cleanDesc
            payloads.append(
                ApprovedDraftItemPayload(
                    type: draft.type,
                    amount: amount,
                    currency: draft.currency,
                    categoryId: draft.categoryId,
                    categoryName: draft.categoryName,
                    description: finalDesc,
                    merchantName: draft.merchantName,
                    transactionDate: draft.transactionDate,
                    notes: nil,
                    rememberMerchant: draft.rememberMerchant
                )
            )
        }

        guard !payloads.isEmpty else { return }

        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        phase = .saving
        do {
            let response = try await VoiceProcessingService.shared.confirmSession(
                sessionId: session.id,
                items: payloads
            )
            AppPreferences.triggerSuccess()
            phase = .saved(
                count: response.savedTransactions.count,
                learnedMemories: response.learnedMemoriesCount
            )
            appState.notifyDataChanged()
            if payloads.contains(where: { $0.type == .expense }) {
                appState.checkBudgetLimitWarning()
            }
        } catch {
            phase = .reviewing
            errorMessage = error.localizedDescription
        }
    }

    func cancelCurrentSession() {
        let sessionId = currentSession?.id
        AppleSpeechRecognizer.shared.cancelActiveRecognition()
        if recorder.isRecording {
            recorder.cancelRecording()
        }
        reset()
        if let sessionId {
            LocalFinanceStore.shared.cancelVoiceSession(sessionId: sessionId)
        }
    }

    func reset() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        phase = .idle
        currentSession = nil
        editableDrafts = []
        clarificationInput = ""
        errorMessage = nil
    }

    private func applySession(_ session: VoiceSession) {
        currentSession = session
        if session.drafts.isEmpty {
            let ctx = try? LocalFinanceStore.shared.fetchExtractionContext()
            let defaultCat = ctx?.categories.first(where: { $0.type == .expense })
            editableDrafts = [
                VoiceDraftTransaction(
                    tempId: "fallback-\(UUID().uuidString.prefix(6))",
                    type: .expense,
                    amount: nil,
                    currency: ctx?.defaultCurrency ?? "IQD",
                    categoryId: defaultCat?.id,
                    categoryName: defaultCat?.nameAr ?? "مصروفات أخرى",
                    description: session.transcript,
                    merchantName: nil,
                    transactionDate: DateHelpers.toISOString(Date()),
                    confidence: 0.7,
                    matchedMemoryId: nil
                )
            ]
        } else {
            editableDrafts = session.drafts
        }

        let hasValidAmount = editableDrafts.contains { ($0.amount ?? 0) > 0 }
        if session.needsClarification && !hasValidAmount {
            phase = .needsClarification
        } else {
            phase = .reviewing
        }
        AppPreferences.triggerImpact(.light)
    }
}
