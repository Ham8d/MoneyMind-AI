import Charts
import SwiftUI

struct DashboardView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = DashboardViewModel()
    @State private var selectedTransaction: Transaction?
    @State private var showingManualAdd = false
    @State private var showingSettings = false
    @State private var showingBudgetSheet = false

    private var numberFormat: NumberDisplayFormat {
        appState.settings.displayNumberFormat
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Header greeting + Settings gear
                    headerSection

                    if viewModel.isLoading && viewModel.dashboard == nil {
                        ProgressView("جاري تحميل ملخصك المالي...")
                            .padding(.top, 48)
                    } else if let dash = viewModel.dashboard {
                        // Main Financial Hero Card
                        DashboardSummaryCard(
                            totals: dash.totals,
                            thisMonth: dash.thisMonth,
                            currency: dash.currency,
                            numberFormat: numberFormat
                        )

                        // Quick Actions: Voice Recording + Manual Add side-by-side
                        quickActionsSection

                        // Always-visible Weekly & Monthly Spending Limits Glass Card (user requested right here!)
                        let budgetStatus = LocalFinanceStore.shared.fetchBudgetStatus()
                        budgetLimitsCard(budgetStatus)

                        // Monthly Summary Strip
                        monthlySummaryCard(dash)

                        // Interactive Swift Charts Activity Card
                        activityChartCard(dash)

                        // Recent Transactions Card
                        recentTransactionsCard(dash)
                    } else if let error = viewModel.errorMessage {
                        EmptyStateView(
                            icon: "exclamationmark.triangle",
                            title: "تعذر تحديث البيانات",
                            subtitle: error,
                            actionTitle: "إعادة المحاولة"
                        ) {
                            Task { await viewModel.load() }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(LiquidGlassBackground())
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await viewModel.load()
            }
            .task(id: appState.dataRefreshTrigger) {
                await viewModel.load()
            }
            .sheet(item: $selectedTransaction) { tx in
                TransactionDetailView(transaction: tx)
            }
            .sheet(isPresented: $showingManualAdd) {
                TransactionEditorSheet(mode: .create)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showingBudgetSheet) {
                BudgetLimitsEditorSheet()
                    .presentationDetents([.fraction(0.76), .large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(34)
                    .presentationBackground(.ultraThinMaterial)
            }
        }
    }

    private var headerSection: some View {
        HStack(spacing: 12) {
            BrandLogoView(size: 46, showGlow: true)

            VStack(alignment: .leading, spacing: 3) {
                Text("أهلاً، \(appState.currentUser?.fullName.components(separatedBy: " ").first ?? "بك")")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                Text("MoneyMind AI")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(MoneyMindTheme.accent)
            }

            Spacer()

            Button {
                AppPreferences.triggerImpact(.light)
                showingSettings = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 14.5, weight: .semibold))
                    Text("الإعدادات")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(MoneyMindTheme.textPrimary)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .liquidGlassPill()
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func budgetLimitsCard(_ status: BudgetStatusSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("الحد الأسبوعي والشهري", systemImage: "target")
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                Spacer()
                Button {
                    AppPreferences.triggerImpact(.light)
                    showingBudgetSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: status.hasAnyLimit ? "slider.horizontal.3" : "plus")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(status.hasAnyLimit ? "تعديل الحدود" : "ضبط الحد")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(MoneyMindTheme.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .liquidGlassPill()
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            // Prominent Overrun Warning Banner
            if let warning = status.warningMessage(numberFormat: numberFormat) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.expense)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("تحذير: تجاوزت الحد المحدد!")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.expense)
                        Text(warning)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(MoneyMindTheme.expenseSoft.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(MoneyMindTheme.expense.opacity(0.32), lineWidth: 1)
                )
            }

            if status.hasAnyLimit {
                if status.hasWeeklyLimit {
                    Button {
                        AppPreferences.triggerImpact(.light)
                        showingBudgetSheet = true
                    } label: {
                        budgetProgressRow(
                            title: "الحد الأسبوعي (آخر 7 أيام)",
                            spent: status.weeklySpent,
                            limit: status.weeklyLimit,
                            currency: status.currency
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if status.hasWeeklyLimit && status.hasMonthlyLimit {
                    Divider().overlay(MoneyMindTheme.hairline)
                }

                if status.hasMonthlyLimit {
                    Button {
                        AppPreferences.triggerImpact(.light)
                        showingBudgetSheet = true
                    } label: {
                        budgetProgressRow(
                            title: "الحد الشهري",
                            spent: status.monthlySpent,
                            limit: status.monthlyLimit,
                            currency: status.currency
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                // Direct 1-tap Weekly & Monthly setup buttons right on Dashboard
                HStack(spacing: 10) {
                    Button {
                        AppPreferences.triggerImpact(.light)
                        showingBudgetSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(MoneyMindTheme.warningSoft)
                                    .frame(width: 34, height: 34)
                                Image(systemName: "calendar.badge.clock")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.warning)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("حد أسبوعي")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("اضغط للتحديد")
                                    .font(.system(size: 11))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        AppPreferences.triggerImpact(.light)
                        showingBudgetSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(MoneyMindTheme.accentSoft)
                                    .frame(width: 34, height: 34)
                                Image(systemName: "target")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.accent)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("حد شهري")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("اضغط للتحديد")
                                    .font(.system(size: 11))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .liquidGlassCard(cornerRadius: 26, padding: 16)
    }

    private func budgetProgressRow(title: String, spent: Double, limit: Double, currency: String) -> some View {
        let safeSpent = max(0, spent)
        let ratio = min(1.0, limit > 0 ? safeSpent / limit : 0)
        let percent = limit > 0 ? (safeSpent / limit) * 100.0 : 0
        let exceeded = safeSpent > limit
        let remaining = max(0, limit - safeSpent)
        let excess = max(0, safeSpent - limit)
        let barColor: Color = exceeded ? MoneyMindTheme.expense : (percent >= 80 ? MoneyMindTheme.warning : MoneyMindTheme.accent)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                Spacer()
                Text("\(String(format: "%.0f", percent))%")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(barColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(barColor.opacity(0.14))
                    .clipShape(Capsule())
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(MoneyMindTheme.secondarySurface)
                        .frame(height: 8)
                    Capsule()
                        .fill(barColor.gradient)
                        .frame(width: max(0, geo.size.width * CGFloat(ratio)), height: 8)
                }
            }
            .frame(height: 8)

            HStack {
                Text("المصروف: \(CurrencyFormatter.format(safeSpent, currency: currency, numberFormat: numberFormat))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
                Spacer()
                if exceeded {
                    Text("تجاوزت بـ \(CurrencyFormatter.format(excess, currency: currency, numberFormat: numberFormat))")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.expense)
                } else {
                    Text("المتبقي: \(CurrencyFormatter.format(remaining, currency: currency, numberFormat: numberFormat))")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(MoneyMindTheme.income)
                }
            }
        }
    }

    private var quickActionsSection: some View {
        HStack(spacing: 12) {
            // Voice Recording CTA
            Button {
                AppPreferences.triggerImpact(.medium)
                appState.selectedTab = .voice
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.24))
                            .frame(width: 40, height: 40)
                        Image(systemName: "mic.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("سجّل بالصوت")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                        Text("باللهجة العراقية")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MoneyMindTheme.aiGradient)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.42), lineWidth: 1.2)
                )
                .shadow(color: MoneyMindTheme.accent.opacity(0.28), radius: 14, y: 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Prominent Manual Entry CTA (iOS 27 Liquid Glass)
            Button {
                AppPreferences.triggerImpact(.light)
                showingManualAdd = true
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(MoneyMindTheme.accentSoft)
                            .frame(width: 40, height: 40)
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("إضافة يدوية")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)
                        Text("مصروف أو إيراد")
                            .font(.system(size: 11.5))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassCard(cornerRadius: 22, padding: 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func monthlySummaryCard(_ dash: DashboardResponse) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ملخص هذا الشهر")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                Spacer()
                Text("\(dash.thisMonth.transactionCount) عمليات")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(MoneyMindTheme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(MoneyMindTheme.accentSoft)
                    .clipShape(Capsule())
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("إيرادات الشهر")
                        .font(.system(size: 12))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                    Text(CurrencyFormatter.format(dash.thisMonth.income, currency: dash.currency, numberFormat: numberFormat))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(MoneyMindTheme.income)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("مصروفات الشهر")
                        .font(.system(size: 12))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                    Text(CurrencyFormatter.format(dash.thisMonth.expense, currency: dash.currency, numberFormat: numberFormat))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(MoneyMindTheme.expense)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .appleCard()
    }

    private func activityChartCard(_ dash: DashboardResponse) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("النشاط المالي")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)
                    Text("آخر 14 يوماً")
                        .font(.system(size: 12))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }
                Spacer()
                HStack(spacing: 12) {
                    legendDot(color: MoneyMindTheme.income, label: "إيراد")
                    legendDot(color: MoneyMindTheme.expense, label: "مصروف")
                }
            }

            let hasData = dash.activityChart.contains { $0.income > 0 || $0.expense > 0 }
            if hasData {
                Chart {
                    ForEach(dash.activityChart) { point in
                        BarMark(
                            x: .value("اليوم", DateHelpers.shortDayLabel(from: point.date)),
                            y: .value("الإيرادات", max(0, point.income))
                        )
                        .foregroundStyle(MoneyMindTheme.income.gradient)
                        .cornerRadius(4)
                        .position(by: .value("النوع", "إيراد"))

                        BarMark(
                            x: .value("اليوم", DateHelpers.shortDayLabel(from: point.date)),
                            y: .value("المصروفات", max(0, point.expense))
                        )
                        .foregroundStyle(MoneyMindTheme.expense.gradient)
                        .cornerRadius(4)
                        .position(by: .value("النوع", "مصروف"))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [4]))
                            .foregroundStyle(MoneyMindTheme.hairline)
                        AxisValueLabel {
                            if let num = value.as(Double.self) {
                                Text(CurrencyFormatter.formatCompact(num, numberFormat: numberFormat))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: 2)) { value in
                        AxisValueLabel {
                            if let label = value.as(String.self) {
                                Text(label)
                                    .font(.system(size: 10))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                    }
                }
                .frame(height: 185)
            } else {
                Text("سجّل أول عملية صوتياً أو يدوياً لعرض الرسم البياني التفاعلي لنشاطك المالي.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            }
        }
        .appleCard()
    }

    private func recentTransactionsCard(_ dash: DashboardResponse) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("آخر العمليات")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                Spacer()

                Button("عرض الكل") {
                    appState.selectedTab = .transactions
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.accent)
            }

            if dash.recentTransactions.isEmpty {
                EmptyStateView(
                    icon: "tray",
                    title: "لا توجد عمليات بعد",
                    subtitle: "سجّل أول مصروف أو إيراد بالصوت أو الإضافة اليدوية",
                    actionTitle: "إضافة عملية يدوية"
                ) {
                    showingManualAdd = true
                }
            } else {
                VStack(spacing: 4) {
                    ForEach(dash.recentTransactions) { tx in
                        Button {
                            selectedTransaction = tx
                        } label: {
                            TransactionRowView(transaction: tx, numberFormat: numberFormat)
                        }
                        .buttonStyle(.plain)

                        if tx.id != dash.recentTransactions.last?.id {
                            Divider().overlay(MoneyMindTheme.hairline)
                        }
                    }
                }
            }
        }
        .appleCard()
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(MoneyMindTheme.textSecondary)
        }
    }
}
