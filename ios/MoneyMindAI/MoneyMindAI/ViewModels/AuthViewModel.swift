import Foundation
import Observation

@MainActor
@Observable
final class AuthViewModel {
    var isRegisterMode = false
    var fullName = ""
    var email = ""
    var password = ""
    var selectedCurrency = "IQD"
    var serverURL = APIConfig.baseURLString
    var showServerConfig = false
    var isLoading = false
    var errorMessage: String?

    func submit(appState: AppState) async {
        errorMessage = nil

        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, cleanEmail.contains("@") else {
            errorMessage = "يرجى إدخال بريد إلكتروني صحيح"
            return
        }

        if isRegisterMode {
            guard fullName.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 else {
                errorMessage = "يرجى إدخال الاسم الكامل"
                return
            }
            guard password.count >= 8 else {
                errorMessage = "كلمة المرور يجب أن تكون 8 أحرف على الأقل"
                return
            }
        } else {
            guard !password.isEmpty else {
                errorMessage = "يرجى إدخال كلمة المرور"
                return
            }
        }

        if !serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            APIConfig.baseURLString = serverURL
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let response: AuthResponse
            if isRegisterMode {
                response = try await AuthService.shared.register(
                    fullName: fullName,
                    email: cleanEmail,
                    password: password,
                    currency: selectedCurrency
                )
            } else {
                response = try await AuthService.shared.login(
                    email: cleanEmail,
                    password: password
                )
            }
            await appState.handleAuthSuccess(response)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
