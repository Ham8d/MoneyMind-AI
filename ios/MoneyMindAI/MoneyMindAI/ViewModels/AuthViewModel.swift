import Foundation
import Observation

@MainActor
@Observable
final class AuthViewModel {
    var isRegisterMode = true
    var fullName = ""
    var email = ""
    var password = ""
    var selectedCurrency = "IQD"
    var connectionMode: AppConnectionMode = APIConfig.connectionMode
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
            guard password.count >= 6 else {
                errorMessage = "كلمة المرور يجب أن تكون 6 أحرف على الأقل"
                return
            }
        } else {
            guard !password.isEmpty else {
                errorMessage = "يرجى إدخال كلمة المرور"
                return
            }
        }

        APIConfig.connectionMode = connectionMode
        if connectionMode == .remoteServer {
            let trimmedURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedURL.isEmpty else {
                errorMessage = "يرجى إدخال رابط خادم Backend API"
                return
            }
            APIConfig.baseURLString = trimmedURL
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
