import SwiftUI

struct AISettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var apiKeyInput = ""
    @State private var isKeySaved = DirectOpenAIService.shared.isConfigured
    @State private var selectedModel = AppPreferences.openAIModel
    @State private var selectedSpeechEngine = AppPreferences.speechEngine
    @State private var isTesting = false
    @State private var statusMessage: String?
    @State private var errorMessage: String?
    @State private var showDeleteAlert = false

    private var maskedKeyPreview: String {
        guard let key = KeychainManager.shared.getOpenAIKey(), key.count > 12 else { return "" }
        let prefix = key.prefix(8)
        let suffix = key.suffix(4)
        return "\(prefix)••••••••\(suffix)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Status Hero Card
                VStack(spacing: 12) {
                    HStack(spacing: 14) {
                        BrandLogoView(size: 54, showGlow: isKeySaved)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("ذكاء MoneyMind AI")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)

                            HStack(spacing: 6) {
                                Circle()
                                    .fill(isKeySaved ? MoneyMindTheme.income : MoneyMindTheme.accent)
                                    .frame(width: 8, height: 8)
                                Text(isKeySaved ? "OpenAI مفعّل ومرتبط بأمان" : "الوضع المحلي (Apple Speech)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(isKeySaved ? MoneyMindTheme.income : MoneyMindTheme.accent)
                            }
                        }

                        Spacer()
                    }

                    Text("عند إضافة مفتاح OpenAI الخاص بك، يعمل التطبيق بمحرك Whisper لفهم اللهجة العراقية بدقة عالية ونموذج GPT لتحليل العمليات والإجابة الذكية على أسئلتك، مع حفظ المفتاح مشفراً داخل Apple Keychain فقط.")
                        .font(.system(size: 13))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .liquidGlassCard(cornerRadius: 24, padding: 18)

                // OpenAI API Key Card
                VStack(alignment: .leading, spacing: 14) {
                    Label("مفتاح OpenAI API", systemImage: "key.fill")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)

                    if isKeySaved {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(MoneyMindTheme.income)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("المفتاح محفوظ في Apple Keychain")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text(maskedKeyPreview)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(MoneyMindTheme.incomeSoft.opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    SecureField("الصق مفتاح sk-proj-... هنا", text: $apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 14, design: .monospaced))
                        .padding(13)
                        .background(MoneyMindTheme.secondarySurface.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if let status = statusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(MoneyMindTheme.income)
                            Text(status)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(MoneyMindTheme.income)
                        }
                    }

                    if let error = errorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(MoneyMindTheme.expense)
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(MoneyMindTheme.expense)
                        }
                    }

                    Button {
                        Task { await verifyAndSaveKey() }
                    } label: {
                        HStack(spacing: 8) {
                            if isTesting {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                                Text(isKeySaved ? "تحديث وفحص المفتاح" : "فحص وحفظ المفتاح في Keychain")
                                    .font(.system(size: 15, weight: .bold))
                            }
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(MoneyMindTheme.aiGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: MoneyMindTheme.accent.opacity(0.24), radius: 10, y: 5)
                    }
                    .disabled(isTesting || apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if isKeySaved {
                        Button(role: .destructive) {
                            showDeleteAlert = true
                        } label: {
                            Label("حذف مفتاح OpenAI والعودة للوضع المحلي", systemImage: "trash")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.expense)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(MoneyMindTheme.expenseSoft.opacity(0.75))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .liquidGlassCard(cornerRadius: 24, padding: 18)

                // Model & Speech Engine Preferences
                VStack(alignment: .leading, spacing: 14) {
                    Label("تفضيلات الذكاء الاصطناعي والصوت", systemImage: "slider.horizontal.3")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("نموذج التحليل والمحادثة")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)

                        Picker("النموذج", selection: $selectedModel) {
                            Text("GPT-4o Mini (سريع واقتصادي)").tag("gpt-4o-mini")
                            Text("GPT-4o (أعلى دقة)").tag("gpt-4o")
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedModel) { _, newValue in
                            AppPreferences.openAIModel = newValue
                            AppPreferences.triggerImpact(.light)
                        }
                    }

                    Divider().overlay(MoneyMindTheme.hairline)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("محرك تحويل الصوت إلى نص")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)

                        Picker("محرك الصوت", selection: $selectedSpeechEngine) {
                            Text("تلقائي (Whisper)").tag("auto")
                            Text("Apple Speech محلي").tag("apple_speech")
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedSpeechEngine) { _, newValue in
                            AppPreferences.speechEngine = newValue
                            AppPreferences.triggerImpact(.light)
                        }

                        Text("في الوضع التلقائي، يستخدم التطبيق OpenAI Whisper عند توفر المفتاح والإنترنت، ويتحول تلقائياً إلى Apple Speech إذا انقطع الإنترنت.")
                            .font(.system(size: 12))
                            .foregroundStyle(MoneyMindTheme.textTertiary)
                    }
                }
                .liquidGlassCard(cornerRadius: 24, padding: 18)
            }
            .padding(18)
        }
        .background(LiquidGlassBackground())
        .navigationTitle("إعدادات الذكاء الاصطناعي")
        .navigationBarTitleDisplayMode(.inline)
        .alert("حذف مفتاح OpenAI؟", isPresented: $showDeleteAlert) {
            Button("حذف المفتاح", role: .destructive) {
                KeychainManager.shared.clearOpenAIKey()
                isKeySaved = false
                apiKeyInput = ""
                statusMessage = "تم حذف المفتاح والعودة إلى محرك Apple Speech المحلي"
                errorMessage = nil
                appState.notifyDataChanged()
            }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("سيتم مسح المفتاح من Apple Keychain ويمكنك إضافته مجدداً في أي وقت.")
        }
    }

    private func verifyAndSaveKey() async {
        let trimmed = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isTesting = true
        statusMessage = nil
        errorMessage = nil
        defer { isTesting = false }

        do {
            _ = try await DirectOpenAIService.shared.verifyAPIKey(trimmed)
            KeychainManager.shared.saveOpenAIKey(trimmed)
            isKeySaved = true
            apiKeyInput = ""
            AppPreferences.triggerSuccess()
            statusMessage = "تم التحقق من المفتاح وحفظه بأمان في Apple Keychain ✓"
            appState.notifyDataChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
