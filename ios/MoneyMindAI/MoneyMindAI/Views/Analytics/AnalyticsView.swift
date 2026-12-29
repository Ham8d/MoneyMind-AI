import Charts
import SwiftUI

struct AnalyticsView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = AnalyticsViewModel()
    @State private var selectedCategoryName: String?

    private var numberFormat: NumberDisplayFormat {
        appState.settings.displayNumberFormat
    }

    var body: some View {
        @Bindable var viewModel = self.viewModel
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Period Selector
                    Picker("الفترة", selection: $viewModel.selectedMonths) {
                        ForEach(viewModel.periodOptions, id: \.months) { option in
                            Text(option.label).tag(option.months)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: viewModel.selectedMonths) { _, _ in
                        Task { await viewModel.load() }
                    }

                    if viewModel.isLoading && viewModel.analytics == nil {
                        ProgressView("جاري تحليل بياناتك المالية...")
                            .padding(.top, 48)
                    } else if let data = viewModel.analytics {
                        // 1. Month-over-Month Comparison Card
                        monthComparisonCard(data)

                        // 2. Monthly Income vs Expense Interactive Chart
                        monthlyComparisonChart(data)

                        // 3. Category Distribution Donut Chart (Swift Charts SectorMark)
                        categoryDistributionCard(data)

                        // 4. Top Spending Categories List
                        topSpendingCard(data)
                    } else if let error = viewModel.errorMessage {
                        EmptyStateView(
                            icon: "chart.bar.xaxis",
                            title: "تعذر تحميل التحليلات",
                            subtitle: error,
                            actionTitle: "إعادة المحاولة"
                        ) {
                            Task { await viewModel.load() }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .background(LiquidGlassBackground())
            .navigationTitle("التحليلات المالية")
            .refreshable {
                await viewModel.load()
            }
            .task(id: appState.dataRefreshTrigger) {
                await viewModel.load()
            }
        }
    }

    private func monthComparisonCard(_ data: AnalyticsResponse) -> some View {
        let comp = data.monthlyComparison
        let masked = appState.isPrivacyModeEnabled
        return VStack(alignment: .leading, spacing: 14) {
            Text("مقارنة هذا الشهر بالشهر الماضي")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(MoneyMindTheme.textPrimary)

            HStack(spacing: 12) {
                comparisonTile(
                    title: "مصروف هذا الشهر",
                    amount: CurrencyFormatter.format(comp.currentMonthExpense, currency: data.currency, numberFormat: numberFormat, masked: masked),
                    changePercent: comp.expenseChangePercent,
                    invertGoodDirection: true
                )

                comparisonTile(
                    title: "إيراد هذا الشهر",
                    amount: CurrencyFormatter.format(comp.currentMonthIncome, currency: data.currency, numberFormat: numberFormat, masked: masked),
                    changePercent: comp.incomeChangePercent,
                    invertGoodDirection: false
                )
            }

            HStack {
                Text("مصروف الشهر الماضي: \(CurrencyFormatter.format(comp.previousMonthExpense, currency: data.currency, numberFormat: numberFormat, masked: masked))")
                    .font(.system(size: 12.5))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
                Spacer()
            }
        }
        .appleCard()
    }

    private func comparisonTile(
        title: String,
        amount: String,
        changePercent: Double?,
        invertGoodDirection: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(MoneyMindTheme.textSecondary)

            Text(amount)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(MoneyMindTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            if let pct = changePercent {
                let isIncrease = pct > 0
                let isPositiveOutcome = invertGoodDirection ? !isIncrease : isIncrease
                HStack(spacing: 4) {
                    Image(systemName: isIncrease ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                    Text("\(String(format: "%.1f", abs(pct)))%")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundStyle(isPositiveOutcome ? MoneyMindTheme.income : MoneyMindTheme.expense)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((isPositiveOutcome ? MoneyMindTheme.incomeSoft : MoneyMindTheme.expenseSoft))
                .clipShape(Capsule())
            } else {
                Text("شهر جديد")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(MoneyMindTheme.cardInnerSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func monthlyComparisonChart(_ data: AnalyticsResponse) -> some View {
        let masked = appState.isPrivacyModeEnabled
        return VStack(alignment: .leading, spacing: 14) {
            Text("المصروفات والإيرادات الشهرية")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(MoneyMindTheme.textPrimary)

            Chart {
                ForEach(data.monthlySeries) { point in
                    BarMark(
                        x: .value("الشهر", point.labelAr),
                        y: .value("الإيرادات", point.income)
                    )
                    .foregroundStyle(MoneyMindTheme.income.gradient)
                    .cornerRadius(6)
                    .position(by: .value("النوع", "إيراد"))

                    BarMark(
                        x: .value("الشهر", point.labelAr),
                        y: .value("المصروفات", point.expense)
                    )
                    .foregroundStyle(MoneyMindTheme.expense.gradient)
                    .cornerRadius(6)
                    .position(by: .value("النوع", "مصروف"))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [4]))
                        .foregroundStyle(MoneyMindTheme.hairline)
                    AxisValueLabel {
                        if let num = val.as(Double.self) {
                            Text(CurrencyFormatter.formatCompact(num, numberFormat: numberFormat, masked: masked))
                                .font(.system(size: 10.5))
                                .foregroundStyle(MoneyMindTheme.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 210)
        }
        .appleCard()
    }

    private func categoryDistributionCard(_ data: AnalyticsResponse) -> some View {
        let nonZeroCategories = data.expenseByCategory.filter { $0.totalAmount > 0 }
        return VStack(alignment: .leading, spacing: 16) {
            Text("توزيع المصروفات حسب التصنيفات")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(MoneyMindTheme.textPrimary)

            if nonZeroCategories.isEmpty {
                Text("لا توجد مصروفات مسجلة خلال هذه الفترة.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
                    .padding(.vertical, 16)
            } else {
                Chart(nonZeroCategories) { item in
                    SectorMark(
                        angle: .value("المبلغ", item.totalAmount),
                        innerRadius: .ratio(0.62),
                        angularInset: 2
                    )
                    .cornerRadius(6)
                    .foregroundStyle(Color(hex: item.colorHex))
                    .opacity(selectedCategoryName == nil || selectedCategoryName == item.categoryNameAr ? 1.0 : 0.4)
                }
                .frame(height: 210)

                // Interactive legend chips
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(nonZeroCategories) { item in
                        Button {
                            withAnimation(.spring(response: 0.3)) {
                                selectedCategoryName = (selectedCategoryName == item.categoryNameAr) ? nil : item.categoryNameAr
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Color(hex: item.colorHex))
                                    .frame(width: 10, height: 10)
                                Text(item.categoryNameAr)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(String(format: "%.0f", max(0, item.percentage)))%")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(MoneyMindTheme.cardInnerSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .appleCard()
    }

    private func topSpendingCard(_ data: AnalyticsResponse) -> some View {
        let nonZeroTop = data.topSpendingCategories.filter { $0.totalAmount > 0 }
        let masked = appState.isPrivacyModeEnabled
        return VStack(alignment: .leading, spacing: 14) {
            Text("أكثر التصنيفات إنفاقاً")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(MoneyMindTheme.textPrimary)

            if nonZeroTop.isEmpty {
                Text("سجّل مصروفاتك لترى أكثر التصنيفات إنفاقاً.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
            } else {
                ForEach(nonZeroTop) { item in
                    VStack(spacing: 8) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(hex: item.colorHex).opacity(0.14))
                                    .frame(width: 34, height: 34)
                                Image(systemName: item.icon)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color(hex: item.colorHex))
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.categoryNameAr)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("\(item.transactionCount) عمليات")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text(CurrencyFormatter.format(item.totalAmount, currency: data.currency, numberFormat: numberFormat, masked: masked))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("\(String(format: "%.1f", max(0, item.percentage)))%")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                        }

                        GeometryReader { geo in
                            let ratio = CGFloat(min(100, max(0, item.percentage)) / 100.0)
                            let safeWidth = max(0, geo.size.width * ratio)
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(MoneyMindTheme.secondarySurface)
                                    .frame(height: 6)
                                Capsule()
                                    .fill(Color(hex: item.colorHex))
                                    .frame(width: safeWidth, height: 6)
                            }
                        }
                        .frame(height: 6)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .appleCard()
    }
}
