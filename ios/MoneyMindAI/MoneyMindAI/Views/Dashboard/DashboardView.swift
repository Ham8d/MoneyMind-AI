import Charts
import SwiftUI

struct DashboardView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = DashboardViewModel()
    @State private var selectedTransaction: Transaction?
    @State private var showingManualAdd = false
    @State private var showingSettings = false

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
            .background(MoneyMindTheme.background.ignoresSafeArea())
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
        }
    }

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("أهلاً، \(appState.currentUser?.fullName.components(separatedBy: " ").first ?? "بك")")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textPrimary)

                Text("ملخصك المالي الذكي")
                    .font(.system(size: 14))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
            }

            Spacer()

            Button {
                showingSettings = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 15, weight: .semibold))
                    Text("الإعدادات")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(MoneyMindTheme.textPrimary)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(MoneyMindTheme.surface)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(MoneyMindTheme.hairline, lineWidth: 1))
                .shadow(color: MoneyMindTheme.softShadow, radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
    }

    private var quickActionsSection: some View {
        HStack(spacing: 12) {
            // Voice Recording CTA
            Button {
                appState.selectedTab = .voice
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.22))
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
                            .foregroundStyle(.white.opacity(0.86))
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(MoneyMindTheme.aiGradient)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: MoneyMindTheme.accent.opacity(0.22), radius: 12, y: 6)
            }
            .buttonStyle(.plain)

            // Prominent Manual Entry CTA
            Button {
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
                .padding(14)
                .background(MoneyMindTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(MoneyMindTheme.hairline, lineWidth: 1)
                )
                .shadow(color: MoneyMindTheme.softShadow, radius: 10, y: 4)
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
