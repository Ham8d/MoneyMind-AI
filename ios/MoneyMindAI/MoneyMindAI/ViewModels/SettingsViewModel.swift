import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    var memories: [FinancialMemory] = []
    var isUpdating = false
    var statusMessage: String?
    var errorMessage: String?

    func toggleFaceID(_ enabled: Bool, appState: AppState) async {
        errorMessage = nil
        if enabled {
            guard BiometricAuthManager.shared.isBiometricAvailable else {
                errorMessage = "Face ID أو Touch ID غير مفعل على هذا الجهاز"
                return
            }
            let authResult = await BiometricAuthManager.shared.authenticate(
                reason: "تأكيد تفعيل القفل البيومتري لحماية بياناتك المالية"
            )
            switch authResult {
            case .success(let ok) where ok:
                break
            default:
                errorMessage = "تم إلغاء التحقق البيومتري"
                return
            }
        }

        await updateRemoteSettings(appState: appState, faceIdEnabled: enabled)
    }

    func updateCurrency(_ currency: String, appState: AppState) async {
        await updateRemoteSettings(appState: appState, defaultCurrency: currency)
        appState.notifyDataChanged()
    }

    func updateDialect(_ dialect: String, appState: AppState) async {
        await updateRemoteSettings(appState: appState, dialect: dialect)
    }

    func updateNumberFormat(_ format: NumberDisplayFormat, appState: AppState) async {
        await updateRemoteSettings(appState: appState, numberFormat: format.rawValue)
    }

    private func updateRemoteSettings(
        appState: AppState,
        defaultCurrency: String? = nil,
        dialect: String? = nil,
        numberFormat: String? = nil,
        faceIdEnabled: Bool? = nil
    ) async {
        isUpdating = true
        errorMessage = nil
        defer { isUpdating = false }

        do {
            let updated = try await SettingsService.shared.updateSettings(
                defaultCurrency: defaultCurrency,
                dialect: dialect,
                numberFormat: numberFormat,
                faceIdEnabled: faceIdEnabled
            )
            appState.settings = updated
            UserDefaults.standard.set(updated.faceIdEnabled, forKey: "moneymind_face_id_enabled")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMemories() async {
        do {
            memories = try await FinancialMemoryService.shared.fetchMemories()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addMemoryRule(phrase: String, category: Category) async {
        let clean = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 2 else { return }
        do {
            let saved = try await FinancialMemoryService.shared.saveMerchantRule(phrase: clean, category: category)
            if let idx = memories.firstIndex(where: { $0.id == saved.id }) {
                memories[idx] = saved
            } else {
                memories.insert(saved, at: 0)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteMemory(_ memory: FinancialMemory) async {
        do {
            try await FinancialMemoryService.shared.deleteMemory(id: memory.id)
            memories.removeAll { $0.id == memory.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearFinancialData(appState: AppState) async {
        isUpdating = true
        errorMessage = nil
        defer { isUpdating = false }

        do {
            try await AuthService.shared.clearAllFinancialData()
            memories = []
            appState.notifyDataChanged()
            statusMessage = "تم حذف جميع البيانات المالية بنجاح"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteAccount(appState: AppState) async {
        isUpdating = true
        errorMessage = nil
        defer { isUpdating = false }

        do {
            try await AuthService.shared.deleteAccount()
            await appState.signOut()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
