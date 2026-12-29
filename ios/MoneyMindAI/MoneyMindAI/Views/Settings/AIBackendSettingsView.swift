import SwiftUI

/// Lets the user either configure a personal OpenAI API key securely in Apple Keychain (for immediate real AI on-device)
/// OR connect to a deployed Backend API (PostgreSQL + OpenAI). Zero secrets are ever hardcoded in app source code.
struct AIBackendSettingsView: View {
    @Environment(AppState.self) private var appState

    @State private var selectedMode: AppConnectionMode = APIConfig.connectionMode
    @State private var openAIKeyInput: String = ""
    @State private var hasSavedOpenAIKey: Bool = DirectOpenAIService.shared.isConfigured
    @State private var isVerifyingKey = false
    @State private var keyStatusMessage: String?
    @State private var isKeyValid = false

    @State private var serverURL: String = APIConfig.baseURLString
    @State private var isTestingServer = false
    @State private var healthStatus: String?
    @State private var isHealthy = false

    private struct HealthResponse: Decodable {
        let status: String
        let database: String?
        let openAIConfigured: Bool?
    }

    var body: some View {
        Form {
            Section("وضع تشغيل الذكاء الاصطناعي") {
                Picker("وضع التشغيل", selection: $selectedMode) {
                    Text("محلي + OpenAI مباشر").tag(AppConnectionMode.local)
                    Text("خادم Backend + PostgreSQL").tag(AppConnectionMode.remoteServer)
                }
                .pickerStyle(.segmented)
            }

            if selectedMode == .local {
                Section("مفتاح OpenAI الشخصي (يُحفظ مشفراً في Keychain جهازك)") {
                    HStack {
                        Image(systemName: hasSavedOpenAIKey ? "checkmark.seal.fill" : "key.fill")
                            .foregroundStyle(hasSavedOpenAIKey ? MoneyMindTheme.income : MoneyMindTheme.textTertiary)
                        Text(hasSavedOpenAIKey ? "OpenAI GPT-4o-mini + Whisper مفعّل ✓" : "غير مفعّل (يعمل بالمحرك المحلي)")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(hasSavedOpenAIKey ? MoneyMindTheme.income : MoneyMindTheme.textSecondary)
                    }

                    SecureField("الصق مفتاح sk-proj-... هنا", text: $openAIKeyInput)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    Button {
                        Task { await verifyAndSaveOpenAIKey() }
                    } label: {
                        HStack {
                            if isVerifyingKey {
                                ProgressView()
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text("فحص وحفظ مفتاح OpenAI في Keychain")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(isVerifyingKey || openAIKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if hasSavedOpenAIKey {
                        Button(role: .destructive) {
                            KeychainManager.shared.clearOpenAIKey()
                            hasSavedOpenAIKey = false
                            keyStatusMessage = "تم حذف المفتاح من Keychain الجهاز"
                            isKeyValid = false
                        } label: {
                            Label("حذف المفتاح المحفوظ", systemImage: "trash")
                        }
                    }

                    if let keyStatusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: isKeyValid ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(isKeyValid ? MoneyMindTheme.income : MoneyMindTheme.expense)
                            Text(keyStatusMessage)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(isKeyValid ? MoneyMindTheme.income : MoneyMindTheme.expense)
                        }
                    }

                    Text("المفتاح يُحفظ فقط داخل Apple Keychain على آيفونك ولا يُرفع لأي خادم أو GitHub. عند تفعيله سيستخدم التطبيق OpenAI Whisper لتحويل كلامك العراقي + GPT-4o-mini لفهم أي جملة بدقة عالية.")
                        .font(.system(size: 12))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }
            } else {
                Section("رابط خادم Backend API (HTTPS)") {
                    TextField("https://moneymind-ai-backend.onrender.com", text: $serverURL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    Button {
                        Task { await testServerConnection() }
                    } label: {
                        HStack {
                            if isTestingServer {
                                ProgressView()
                            } else {
                                Image(systemName: "antenna.radiowaves.left.and.right")
                            }
                            Text("فحص الاتصال بالخادم")
                        }
                    }
                    .disabled(isTestingServer || serverURL.trimmingCharacters(in: .whitespaces).isEmpty)

                    if let healthStatus {
                        HStack(spacing: 8) {
                            Image(systemName: isHealthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(isHealthy ? MoneyMindTheme.income : MoneyMindTheme.expense)
                            Text(healthStatus)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(isHealthy ? MoneyMindTheme.income : MoneyMindTheme.expense)
                        }
                    }
                }
            }

            Section {
                Button {
                    Task { await applyMode() }
                } label: {
                    Text("حفظ وضع التشغيل")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(MoneyMindTheme.accent)
                }
            }
        }
        .navigationTitle("ربط الذكاء الاصطناعي")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func verifyAndSaveOpenAIKey() async {
        let key = openAIKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }

        isVerifyingKey = true
        keyStatusMessage = nil
        defer { isVerifyingKey = false }

        let result = await DirectOpenAIService.shared.verifyAPIKey(key)
        isKeyValid = result.ok
        keyStatusMessage = result.message

        if result.ok {
            KeychainManager.shared.saveOpenAIKey(key)
            hasSavedOpenAIKey = true
            openAIKeyInput = ""
            APIConfig.connectionMode = .local
        }
    }

    private func testServerConnection() async {
        isTestingServer = true
        healthStatus = nil
        isHealthy = false
        defer { isTestingServer = false }

        let cleaned = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = cleaned.hasSuffix("/") ? String(cleaned.dropLast()) : cleaned
        guard let url = URL(string: "\(normalized)/health") else {
            healthStatus = "الرابط غير صالح"
            return
        }

        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                healthStatus = "الخادم لم يستجب بشكل صحيح"
                return
            }
            if let decoded = try? JSONDecoder().decode(HealthResponse.self, from: data) {
                let aiState = decoded.openAIConfigured == true ? "OpenAI مفعّل ✓" : "مفتاح OPENAI_API_KEY غير مضبوط"
                isHealthy = decoded.status == "ok"
                healthStatus = "متصل (\(decoded.database ?? "DB")) • \(aiState)"
            } else {
                isHealthy = true
                healthStatus = "تم الاتصال بالخادم بنجاح"
            }
        } catch {
            healthStatus = "تعذر الوصول للخادم: \(error.localizedDescription)"
        }
    }

    private func applyMode() async {
        APIConfig.connectionMode = selectedMode
        if selectedMode == .remoteServer {
            APIConfig.baseURLString = serverURL
            await appState.signOut()
        } else {
            await appState.bootstrap()
        }
    }
}
