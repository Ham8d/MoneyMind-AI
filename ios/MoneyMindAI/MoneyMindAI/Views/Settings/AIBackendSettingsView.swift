import SwiftUI

/// Lets the user switch between instant On-Device Mode and Cloud Backend API (PostgreSQL + OpenAI GPT-4o & Whisper)
/// directly from Settings, with a live `/health` server verification button.
struct AIBackendSettingsView: View {
    @Environment(AppState.self) private var appState

    @State private var selectedMode: AppConnectionMode = APIConfig.connectionMode
    @State private var serverURL: String = APIConfig.baseURLString
    @State private var isTesting = false
    @State private var healthStatus: String?
    @State private var isHealthy = false

    private struct HealthResponse: Decodable {
        let status: String
        let database: String?
        let openAIConfigured: Bool?
    }

    var body: some View {
        Form {
            Section("محرك الذكاء الاصطناعي") {
                Picker("وضع التشغيل", selection: $selectedMode) {
                    Text("محلي على الجهاز (فوري)").tag(AppConnectionMode.local)
                    Text("خادم OpenAI + PostgreSQL").tag(AppConnectionMode.remoteServer)
                }
                .pickerStyle(.segmented)

                if selectedMode == .local {
                    Text("يعتمد على محرك الفهم المحلي + Apple Speech بالعراقية بدون الحاجة لسيرفر. لفهم محادثات معقدة جداً بالذكاء الاصطناعي الكامل، فعّل خيار خادم OpenAI + PostgreSQL.")
                        .font(.system(size: 13))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                } else {
                    Text("يتصل بخادم MoneyMind AI المنشور (مثل Render) حيث يُحفظ مفتاح OPENAI_API_KEY بأمان على السيرفر وتتم معالجة الصوت عبر OpenAI Speech-to-Text + GPT-4o-mini.")
                        .font(.system(size: 13))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }
            }

            if selectedMode == .remoteServer {
                Section("رابط الخادم (HTTPS)") {
                    TextField("https://moneymind-ai-backend.onrender.com", text: $serverURL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                            } else {
                                Image(systemName: "antenna.radiowaves.left.and.right")
                            }
                            Text("فحص الاتصال بالخادم وOpenAI")
                        }
                    }
                    .disabled(isTesting || serverURL.trimmingCharacters(in: .whitespaces).isEmpty)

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
                    Task { await applySettings() }
                } label: {
                    Text("حفظ وتطبيق الوضع المختار")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(MoneyMindTheme.accent)
                }
            }

            Section("كيف تنشر خادم OpenAI مجاناً خلال دقيقتين؟") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("1. ادخل على render.com وسجّل بحساب GitHub.")
                    Text("2. اختر New → Blueprint وحدّد مستودع MoneyMind-AI.")
                    Text("3. أدخل مفتاح OPENAI_API_KEY في متغيرات البيئة على السيرفر.")
                    Text("4. انسخ رابط الـ HTTPS الناتج والصقه في الحقل أعلاه.")
                }
                .font(.system(size: 13))
                .foregroundStyle(MoneyMindTheme.textSecondary)
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("الذكاء الاصطناعي والخادم")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func testConnection() async {
        isTesting = true
        healthStatus = nil
        isHealthy = false
        defer { isTesting = false }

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
                let aiState = decoded.openAIConfigured == true ? "OpenAI مفعّل ✓" : "مفتاح OPENAI_API_KEY غير مضبوط بعد"
                isHealthy = decoded.status == "ok"
                healthStatus = "متصل بالخادم (\(decoded.database ?? "DB")) • \(aiState)"
            } else {
                isHealthy = true
                healthStatus = "تم الاتصال بالخادم بنجاح"
            }
        } catch {
            healthStatus = "تعذر الوصول للخادم: \(error.localizedDescription)"
        }
    }

    private func applySettings() async {
        APIConfig.connectionMode = selectedMode
        if selectedMode == .remoteServer {
            APIConfig.baseURLString = serverURL
            await appState.signOut()
        } else {
            await appState.bootstrap()
        }
    }
}
