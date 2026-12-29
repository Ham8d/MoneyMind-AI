import SwiftUI

struct AIVoiceView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = VoiceViewModel()

    private let examplePhrases = [
        "اشتريت غداء بعشرة آلاف دينار",
        "دفعت 25 ألف للبنزين",
        "استلمت راتبي مليون ونصف",
        "اشتريت ملابس بـ 75 ألف",
        "استلمت 50 ألف من العمل"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // Header
                    VStack(spacing: 8) {
                        Text("التسجيل الصوتي الذكي")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)

                        Text(statusSubtitle)
                            .font(.system(size: 14.5))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                            .multilineTextAlignment(.center)

                        NavigationLink {
                            AIBackendSettingsView()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: DirectOpenAIService.shared.isConfigured || !APIConfig.isLocalMode ? "sparkles" : "key.fill")
                                    .font(.system(size: 11.5, weight: .bold))
                                Text(
                                    DirectOpenAIService.shared.isConfigured || !APIConfig.isLocalMode
                                    ? "OpenAI GPT-4o + Whisper مفعّل ✓"
                                    : "اضغط هنا لإدخال مفتاح OpenAI للذكاء الفائق"
                                )
                                .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(DirectOpenAIService.shared.isConfigured || !APIConfig.isLocalMode ? MoneyMindTheme.income : MoneyMindTheme.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(DirectOpenAIService.shared.isConfigured || !APIConfig.isLocalMode ? MoneyMindTheme.incomeSoft : MoneyMindTheme.accentSoft)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 10)

                    // Center Voice Orb (visible in idle / listening / processing)
                    if viewModel.phase == .idle || viewModel.phase == .listening || viewModel.phase == .processing {
                        VStack(spacing: 18) {
                            VoiceOrbView(
                                isListening: viewModel.phase == .listening,
                                isProcessing: viewModel.phase == .processing,
                                powerLevel: viewModel.recorder.normalizedPower
                            ) {
                                Task { await viewModel.toggleRecording() }
                            }

                            if viewModel.phase == .listening {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(MoneyMindTheme.expense)
                                        .frame(width: 8, height: 8)
                                    Text(formatDuration(viewModel.recorder.elapsedSeconds))
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .appleGlass(cornerRadius: 20)
                            }
                        }
                        .padding(.vertical, 8)
                    }

                    // Error banner
                    if let error = viewModel.errorMessage {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(MoneyMindTheme.expense)
                            Text(error)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(MoneyMindTheme.expense)
                            Spacer()
                        }
                        .padding(14)
                        .background(MoneyMindTheme.expenseSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    // Phase-specific content
                    switch viewModel.phase {
                    case .idle:
                        idleHelperSection
                    case .listening:
                        listeningTipCard
                    case .processing:
                        processingCard
                    case .needsClarification:
                        clarificationSection
                    case .reviewing, .saving:
                        reviewAndConfirmSection
                    case .saved(let count, let learned):
                        savedSuccessCard(count: count, learnedMemories: learned)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .background(MoneyMindTheme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var statusSubtitle: String {
        switch viewModel.phase {
        case .idle:
            return "اضغط الميكروفون وتحدث بشكل طبيعي بالعراقية أو الفصحى"
        case .listening:
            return "جاري الاستماع... اضغط مرة أخرى عند الانتهاء"
        case .processing:
            return "جاري تحويل الكلام إلى نص واستخراج العمليات بالذكاء الاصطناعي..."
        case .needsClarification:
            return "نحتاج توضيحاً بسيطاً قبل حفظ العملية"
        case .reviewing:
            return "راجع العمليات المستخرجة وعدّلها ثم اضغط تأكيد للحفظ"
        case .saving:
            return "جاري حفظ العمليات في حسابك..."
        case .saved:
            return "تم الحفظ بنجاح!"
        }
    }

    private var idleHelperSection: some View {
        @Bindable var viewModel = self.viewModel
        return VStack(spacing: 16) {
            // Quick examples (tappable to test/try instantly)
            VStack(alignment: .leading, spacing: 12) {
                Text("أمثلة يمكنك قولها (أو اضغط للتجربة)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                VStack(spacing: 8) {
                    ForEach(examplePhrases, id: \.self) { phrase in
                        Button {
                            viewModel.quickTextInput = phrase
                            Task { await viewModel.processTypedUtterance() }
                        } label: {
                            HStack {
                                Image(systemName: "quote.opening")
                                    .font(.system(size: 12))
                                    .foregroundStyle(MoneyMindTheme.accent)
                                Text(phrase)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                                    .font(.system(size: 12))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(MoneyMindTheme.secondarySurface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .appleCard()

            // Quick Text Input Mode (for quiet places / Simulator testing)
            VStack(alignment: .leading, spacing: 10) {
                Text("أو اكتب جملتك المالية مباشرة")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(MoneyMindTheme.textSecondary)

                HStack(spacing: 8) {
                    TextField("مثال: اشتريت غداء بـ 10 آلاف وبنزين بـ 25 ألف", text: $viewModel.quickTextInput)
                        .font(.system(size: 14))
                        .padding(12)
                        .background(MoneyMindTheme.secondarySurface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button {
                        Task { await viewModel.processTypedUtterance() }
                    } label: {
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(MoneyMindTheme.aiGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(viewModel.quickTextInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .appleCard(cornerRadius: 20, padding: 16)
        }
    }

    private var listeningTipCard: some View {
        VStack(spacing: 10) {
            Text("يمكنك ذكر أكثر من عملية في نفس التسجيل الصوتي")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.textPrimary)

            Text("مثال: «اشتريت غداء بعشرة آلاف ودفعت 25 ألف للبنزين»")
                .font(.system(size: 13))
                .foregroundStyle(MoneyMindTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button("إلغاء التسجيل", role: .destructive) {
                Task { await viewModel.cancelCurrentSession() }
            }
            .font(.system(size: 13.5, weight: .semibold))
            .padding(.top, 6)
        }
        .appleCard()
    }

    private var processingCard: some View {
        VStack(spacing: 12) {
            Text("جاري التحليل الذكي...")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(MoneyMindTheme.textPrimary)
            Text("يتم تطبيق ذاكرتك المالية الشخصية واستخراج التفاصيل بدقة دون حفظ تلقائي.")
                .font(.system(size: 13.5))
                .foregroundStyle(MoneyMindTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .appleCard()
    }

    private var clarificationSection: some View {
        @Bindable var viewModel = self.viewModel
        return VStack(alignment: .leading, spacing: 14) {
            if let transcript = viewModel.currentSession?.transcript {
                transcriptCard(transcript)
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "questionmark.circle.fill")
                        .foregroundStyle(MoneyMindTheme.warning)
                    Text("توضيح مطلوب")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)
                }

                Text(viewModel.currentSession?.clarificationQuestion ?? "كم كان المبلغ بالضبط؟")
                    .font(.system(size: 14.5))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                HStack(spacing: 8) {
                    TextField("مثال: 25 ألف دينار", text: $viewModel.clarificationInput)
                        .padding(12)
                        .background(MoneyMindTheme.secondarySurface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button("إرسال") {
                        Task { await viewModel.submitClarification() }
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(MoneyMindTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button("إلغاء والبدء من جديد", role: .destructive) {
                    Task { await viewModel.cancelCurrentSession() }
                }
                .font(.system(size: 13, weight: .medium))
            }
            .appleCard()
        }
    }

    private var reviewAndConfirmSection: some View {
        @Bindable var viewModel = self.viewModel
        return VStack(alignment: .leading, spacing: 16) {
            if let transcript = viewModel.currentSession?.transcript {
                transcriptCard(transcript)
            }

            HStack {
                Text("العمليات المستخرجة (\(viewModel.editableDrafts.count))")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                Spacer()
                Text("لن تُحفظ إلا بعد موافقتك")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.accent)
            }

            ForEach($viewModel.editableDrafts) { $draft in
                DraftTransactionReviewCard(
                    draft: $draft,
                    categories: appState.categories
                ) {
                    viewModel.removeDraft(id: draft.id)
                }
            }

            HStack(spacing: 12) {
                Button {
                    Task { await viewModel.cancelCurrentSession() }
                } label: {
                    Text("إلغاء")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(MoneyMindTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(MoneyMindTheme.hairline, lineWidth: 1)
                        )
                }

                Button {
                    Task { await viewModel.confirmAndSaveAll(appState: appState) }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.phase == .saving {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                            Text("تأكيد وحفظ (\(viewModel.editableDrafts.count))")
                                .font(.system(size: 15, weight: .bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(MoneyMindTheme.aiGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: MoneyMindTheme.accent.opacity(0.25), radius: 12, y: 6)
                }
                .disabled(viewModel.phase == .saving)
            }
        }
    }

    private func transcriptCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("النص المستخرج", systemImage: "text.quote")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.accent)

            Text(text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(MoneyMindTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appleCard(cornerRadius: 18, padding: 14)
    }

    private func savedSuccessCard(count: Int, learnedMemories: Int) -> some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(MoneyMindTheme.incomeSoft)
                    .frame(width: 72, height: 72)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(MoneyMindTheme.income)
            }

            VStack(spacing: 6) {
                Text("تم حفظ \(count) عملية بنجاح")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                if learnedMemories > 0 {
                    Text("تم تحديث ذاكرتك المالية بـ \(learnedMemories) تفضيل جديد")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.accent)
                }
            }

            HStack(spacing: 12) {
                Button("تسجيل جديد") {
                    viewModel.reset()
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(MoneyMindTheme.aiGradient)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button("عرض الرئيسية") {
                    viewModel.reset()
                    appState.selectedTab = .dashboard
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(MoneyMindTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .appleCard(cornerRadius: 26, padding: 24)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
