import SwiftUI

struct AIVoiceView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = VoiceViewModel()
    @State private var showingManualAdd = false
    @State private var showingAISettings = false

    private let examplePhrases = [
        "صرفت ٢٥ ألف للبنزين",
        "اشتريت غداء بعشرة آلاف دينار",
        "استلمت راتبي مليون ونصف",
        "اشتريت ملابس بـ 75 ألف",
        "صرفت 15 ألف غداء و25 ألف بنزين"
    ]

    private var isOpenAIActive: Bool {
        DirectOpenAIService.shared.isConfigured
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Header with Brand Logo & Live AI Engine Pill
                    VStack(spacing: 10) {
                        BrandLogoView(size: 52, showGlow: viewModel.phase == .listening || isOpenAIActive)

                        Text("التسجيل الصوتي الذكي")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)

                        Text(statusSubtitle)
                            .font(.system(size: 14.5))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                            .multilineTextAlignment(.center)

                        Button {
                            AppPreferences.triggerImpact(.light)
                            showingAISettings = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isOpenAIActive ? "sparkles" : "waveform.circle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                Text(isOpenAIActive ? "OpenAI مفعّل • Whisper + GPT" : "Apple Speech • اضغط لتفعيل OpenAI")
                                    .font(.system(size: 12, weight: .semibold))
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .foregroundStyle(isOpenAIActive ? MoneyMindTheme.income : MoneyMindTheme.accent)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .liquidGlassPill(tint: isOpenAIActive ? MoneyMindTheme.income : MoneyMindTheme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)

                    // Center Voice Orb
                    if viewModel.phase == .idle || viewModel.phase == .listening || viewModel.phase == .processing {
                        VStack(spacing: 16) {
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
                        .padding(.vertical, 6)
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
            .scrollDismissesKeyboard(.interactively)
            .background(LiquidGlassBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingManualAdd = true
                    } label: {
                        Label("إضافة يدوية", systemImage: "plus.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.accent)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("تم") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                    .fontWeight(.bold)
                }
            }
            .sheet(isPresented: $showingManualAdd) {
                TransactionEditorSheet(mode: .create)
            }
            .sheet(isPresented: $showingAISettings) {
                NavigationStack {
                    AISettingsView()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("تم") { showingAISettings = false }
                                    .fontWeight(.bold)
                            }
                        }
                }
            }
        }
    }

    private var statusSubtitle: String {
        switch viewModel.phase {
        case .idle:
            return "اضغط الميكروفون وتحدث بشكل طبيعي بالعراقية أو الفصحى"
        case .listening:
            return "جاري الاستماع... اضغط مرة أخرى عند الانتهاء"
        case .processing:
            return "جاري تحويل الصوت وفهم العملية المالية..."
        case .needsClarification:
            return "نحتاج توضيح المبلغ قبل حفظ العملية"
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
            // Quick Text Input
            VStack(alignment: .leading, spacing: 10) {
                Text("أو اكتب جملتك المالية مباشرة")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(MoneyMindTheme.textSecondary)

                HStack(spacing: 8) {
                    TextField("مثال: صرفت ٢٥ ألف بنزين وعشرة آلاف غداء", text: $viewModel.quickTextInput)
                        .font(.system(size: 14))
                        .padding(12)
                        .background(MoneyMindTheme.secondarySurface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button {
                        Task { await viewModel.processTypedUtterance() }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.accent)
                    }
                    .disabled(viewModel.quickTextInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .appleCard(cornerRadius: 20, padding: 16)

            // Quick examples (tappable)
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
        }
    }

    private var listeningTipCard: some View {
        VStack(spacing: 10) {
            Text("يمكنك ذكر أكثر من عملية في نفس التسجيل الصوتي")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.textPrimary)

            Text("مثال: «صرفت ٢٥ ألف للبنزين واشتريت غداء بعشرة آلاف»")
                .font(.system(size: 13))
                .foregroundStyle(MoneyMindTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button("إلغاء التسجيل", role: .destructive) {
                viewModel.cancelCurrentSession()
            }
            .font(.system(size: 13.5, weight: .semibold))
            .padding(.top, 6)
        }
        .appleCard()
    }

    private var processingCard: some View {
        VStack(spacing: 12) {
            Text("جاري التحليل...")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(MoneyMindTheme.textPrimary)
            Text("يتم تحويل كلامك باللهجة العراقية وتطبيق ذاكرتك المالية دون حفظ تلقائي.")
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

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(MoneyMindTheme.warning)
                    Text("أكمل المبلغ أو عدّل العملية مباشرة بالأسفل")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)
                }

                if let q = viewModel.currentSession?.clarificationQuestion {
                    Text(q)
                        .font(.system(size: 13.5))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }

                HStack(spacing: 8) {
                    TextField("أو اكتب التوضيح هنا (مثال: 25 ألف)", text: $viewModel.clarificationInput)
                        .padding(11)
                        .background(MoneyMindTheme.secondarySurface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button("تحديث") {
                        Task { await viewModel.submitClarification() }
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(MoneyMindTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .appleCard(cornerRadius: 20, padding: 14)

            // Always show the full editable cards so user can pick مصروف/إيراد, amount, category, description & save right away!
            reviewCardsAndActions
        }
    }

    private var reviewAndConfirmSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let transcript = viewModel.currentSession?.transcript {
                transcriptCard(transcript)
            }
            reviewCardsAndActions
        }
    }

    private var reviewCardsAndActions: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("مراجعة وتعديل العمليات (\(viewModel.editableDrafts.count))")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                Spacer()
                Button {
                    viewModel.addBlankDraft(currency: appState.settings.defaultCurrency, categories: appState.categories)
                } label: {
                    Label("إضافة عملية", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.accent)
                }
            }

            ForEach(viewModel.editableDrafts) { draft in
                DraftTransactionReviewCard(
                    draft: draft,
                    categories: appState.categories,
                    onUpdate: { updated in
                        if let idx = viewModel.editableDrafts.firstIndex(where: { $0.id == updated.id }) {
                            viewModel.editableDrafts[idx] = updated
                        }
                    },
                    onDelete: {
                        let idToRemove = draft.id
                        DispatchQueue.main.async {
                            viewModel.removeDraft(id: idToRemove)
                        }
                    }
                )
            }

            HStack(spacing: 12) {
                Button {
                    viewModel.cancelCurrentSession()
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
