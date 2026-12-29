import SwiftUI

struct TransactionRowView: View {
    let transaction: Transaction
    let numberFormat: NumberDisplayFormat
    var isPrivacyMode: Bool = false

    private var accentColor: Color {
        if let hex = transaction.category?.colorHex {
            return Color(hex: hex)
        }
        return transaction.type == .income ? MoneyMindTheme.income : MoneyMindTheme.accent
    }

    private var iconName: String {
        transaction.category?.icon ?? (transaction.type == .income ? "arrow.down.left.circle.fill" : "bag.fill")
    }

    var body: some View {
        HStack(spacing: 14) {
            // Category Icon Badge
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(accentColor.opacity(0.14))
                    .frame(width: 46, height: 46)

                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            // Description & Metadata
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(transaction.description)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)
                        .lineLimit(1)

                    if transaction.isVoiceRecorded {
                        Image(systemName: "waveform")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(MoneyMindTheme.accentSoft)
                            .clipShape(Capsule())
                    }
                }

                HStack(spacing: 6) {
                    Text(transaction.category?.nameAr ?? "غير مصنف")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)

                    Text("•")
                        .foregroundStyle(MoneyMindTheme.textTertiary)

                    Text(DateHelpers.formatArabicDate(transaction.parsedDate, numberFormat: numberFormat))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(MoneyMindTheme.textTertiary)
                }
            }

            Spacer(minLength: 8)

            // Amount
            Text(
                CurrencyFormatter.format(
                    transaction.type == .income ? transaction.amount : -transaction.amount,
                    currency: transaction.currency,
                    numberFormat: numberFormat,
                    showSign: true,
                    masked: isPrivacyMode
                )
            )
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(transaction.type == .income ? MoneyMindTheme.income : MoneyMindTheme.textPrimary)
            .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
