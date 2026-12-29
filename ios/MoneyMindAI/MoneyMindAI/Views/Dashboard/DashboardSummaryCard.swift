import SwiftUI

struct DashboardSummaryCard: View {
    let totals: FinancialTotals
    let thisMonth: MonthSummary
    let currency: String
    let numberFormat: NumberDisplayFormat
    var isPrivacyMode: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("الرصيد الصافي")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)

                    Text(CurrencyFormatter.format(totals.balance, currency: currency, numberFormat: numberFormat, masked: isPrivacyMode))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(MoneyMindTheme.textPrimary)
                        .contentTransition(.numericText())
                }

                Spacer()

                HStack(spacing: 5) {
                    Circle()
                        .fill(thisMonth.net >= 0 ? MoneyMindTheme.income : MoneyMindTheme.expense)
                        .frame(width: 7, height: 7)
                    Text("هذا الشهر")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .liquidGlassPill(tint: thisMonth.net >= 0 ? MoneyMindTheme.income : MoneyMindTheme.expense)
            }

            Divider()
                .overlay(MoneyMindTheme.hairline)

            HStack(spacing: 12) {
                metricPill(
                    title: "إجمالي الإيرادات",
                    value: CurrencyFormatter.format(totals.totalIncome, currency: currency, numberFormat: numberFormat, masked: isPrivacyMode),
                    icon: "arrow.down.left",
                    tint: MoneyMindTheme.income,
                    softTint: MoneyMindTheme.incomeSoft
                )

                metricPill(
                    title: "إجمالي المصروفات",
                    value: CurrencyFormatter.format(totals.totalExpense, currency: currency, numberFormat: numberFormat, masked: isPrivacyMode),
                    icon: "arrow.up.right",
                    tint: MoneyMindTheme.expense,
                    softTint: MoneyMindTheme.expenseSoft
                )
            }
        }
        .liquidGlassCard(cornerRadius: 28, padding: 20)
    }

    private func metricPill(
        title: String,
        value: String,
        icon: String,
        tint: Color,
        softTint: Color
    ) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(softTint)
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(MoneyMindTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(MoneyMindTheme.cardInnerSurface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(MoneyMindTheme.cardInnerBorder, lineWidth: 1)
        )
    }
}
