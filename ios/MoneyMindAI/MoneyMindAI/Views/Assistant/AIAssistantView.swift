import SwiftUI

struct AIAssistantView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = AssistantViewModel()
    @State private var showClearConfirm = false

    private var numberFormat: NumberDisplayFormat {
        appState.settings.displayNumberFormat
    }

    var body: some View {
        @Bindable var viewModel = self.viewModel
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 14) {
                            if viewModel.messages.isEmpty && !viewModel.isLoadingHistory {
                                welcomeCard
                            } else {
                                ForEach(viewModel.messages) { msg in
                                    messageBubble(msg)
                                        .id(msg.id)
                                }
                            }

                            if viewModel.isSending {
                                HStack(spacing: 10) {
                                    ProgressView()
                                        .tint(MoneyMindTheme.accent)
                                    Text("جاري تحليل بياناتك الحقيقية...")
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                    Spacer()
                                }
                                .padding(14)
                                .background(MoneyMindTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .id("typing-indicator")
                            }

                            if let error = viewModel.errorMessage {
                                Text(error)
                                    .font(.system(size: 13))
                                    .foregroundStyle(MoneyMindTheme.expense)
                                    .padding(12)
                                    .frame(maxWidth: .infinity)
                                    .background(MoneyMindTheme.expenseSoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                    }
                    .onChange(of: viewModel.messages.count) { _, _ in
                        withAnimation {
                            if let lastId = viewModel.messages.last?.id {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }

                // Quick suggested questions bar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(viewModel.suggestedQuestions, id: \.self) { question in
                            Button {
                                Task { await viewModel.send(question) }
                            } label: {
                                Text(question)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(MoneyMindTheme.accent)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(MoneyMindTheme.accentSoft)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isSending)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }

                // Input Composer Bar (iOS 27 Liquid Glass)
                HStack(spacing: 10) {
                    TextField("اسأل عن مصروفاتك أو علّم الذاكرة المالية...", text: $viewModel.inputText, axis: .vertical)
                        .lineLimit(1...4)
                        .font(.system(size: 15))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(MoneyMindTheme.cardInnerSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1.1)
                        )

                    Button {
                        AppPreferences.triggerImpact(.light)
                        Task { await viewModel.send() }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(
                                viewModel.inputText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSending
                                ? AnyShapeStyle(MoneyMindTheme.textTertiary)
                                : AnyShapeStyle(MoneyMindTheme.aiGradient)
                            )
                            .clipShape(Circle())
                            .contentShape(Circle())
                    }
                    .disabled(viewModel.inputText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSending)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .overlay(alignment: .top) {
                    Divider().overlay(MoneyMindTheme.hairline)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(LiquidGlassBackground())
            .navigationTitle("المساعد الذكي")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !viewModel.messages.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            showClearConfirm = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                        }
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
            .alert("مسح سجل المحادثة؟", isPresented: $showClearConfirm) {
                Button("مسح المحادثة", role: .destructive) {
                    Task { await viewModel.clearHistory() }
                }
                Button("إلغاء", role: .cancel) {}
            } message: {
                Text("سيتم حذف جميع الرسائل السابقة من شاشة المساعد.")
            }
            .task {
                await viewModel.loadHistory()
            }
        }
    }

    private var welcomeCard: some View {
        VStack(spacing: 14) {
            BrandLogoView(size: 72, showGlow: true)

            VStack(spacing: 6) {
                Text("مساعد MoneyMind الذكي")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                HStack(spacing: 6) {
                    Circle()
                        .fill(MoneyMindTheme.income)
                        .frame(width: 7, height: 7)
                    Text("محرك التحليل المالي الحقيقي • سريع ومجاني")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MoneyMindTheme.income)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .liquidGlassPill(tint: MoneyMindTheme.income)

                Text("جميع الإجابات تُحسب برمجياً من بياناتك الحقيقية، ويمكنك أيضاً تعليمه تصنيفات المتاجر مثل: «مطعم أبو علي يصنف ضمن المطاعم».")
                    .font(.system(size: 13.5))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
        }
        .liquidGlassCard(cornerRadius: 26, padding: 22)
        .padding(.top, 16)
    }

    private func messageBubble(_ message: AssistantMessage) -> some View {
        let masked = appState.isPrivacyModeEnabled
        return HStack {
            if message.isUser { Spacer(minLength: 42) }

            VStack(alignment: .leading, spacing: 8) {
                if !message.isUser {
                    HStack(spacing: 6) {
                        BrandLogoView(size: 20)
                        Text("MoneyMind AI • محسوب من بياناتك الحقيقية")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                    }
                }

                Text(message.content)
                    .font(.system(size: 15))
                    .foregroundStyle(message.isUser ? .white : MoneyMindTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let metrics = message.computedMetrics, !message.isUser {
                    HStack(spacing: 10) {
                        metricBadge(
                            label: "الرصيد",
                            value: CurrencyFormatter.format(metrics.allTime.balance, currency: metrics.currency, numberFormat: numberFormat, masked: masked)
                        )
                        metricBadge(
                            label: "مصروف الشهر",
                            value: CurrencyFormatter.format(metrics.thisMonth.expense, currency: metrics.currency, numberFormat: numberFormat, masked: masked)
                        )
                    }
                    .padding(.top, 4)
                }
            }
            .padding(14)
            .background(
                message.isUser
                ? AnyShapeStyle(MoneyMindTheme.aiGradient)
                : AnyShapeStyle(.ultraThinMaterial)
            )
            .background(message.isUser ? Color.clear : MoneyMindTheme.cardInnerSurface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        message.isUser
                        ? AnyShapeStyle(Color.white.opacity(0.28))
                        : AnyShapeStyle(MoneyMindTheme.glassRimGradient),
                        lineWidth: 1
                    )
            )
            .shadow(color: MoneyMindTheme.softShadow, radius: 10, y: 4)

            if !message.isUser { Spacer(minLength: 32) }
        }
    }

    private func metricBadge(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(MoneyMindTheme.textTertiary)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(MoneyMindTheme.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(MoneyMindTheme.background)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
