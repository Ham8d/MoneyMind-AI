import SwiftUI

struct DraftTransactionReviewCard: View {
    @Binding var draft: VoiceDraftTransaction
    let categories: [Category]
    let onDelete: () -> Void

    @State private var amountText: String = ""

    private var filteredCategories: [Category] {
        categories.filter { $0.type == draft.type }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top bar: type badge + memory badge + delete
            HStack {
                Picker("النوع", selection: $draft.type) {
                    Text("مصروف").tag(TransactionType.expense)
                    Text("إيراد").tag(TransactionType.income)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)

                if draft.matchedMemoryId != nil {
                    HStack(spacing: 4) {
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 11))
                        Text("من ذاكرتك")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(MoneyMindTheme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(MoneyMindTheme.accentSoft)
                    .clipShape(Capsule())
                }

                Spacer()

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.expense)
                        .padding(8)
                        .background(MoneyMindTheme.expenseSoft)
                        .clipShape(Circle())
                }
            }

            // Amount + Currency
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("المبلغ")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)

                    TextField("أدخل المبلغ", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .padding(12)
                        .background(MoneyMindTheme.secondarySurface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .onChange(of: amountText) { _, newValue in
                            draft.amount = ArabicNumberConverter.parseDouble(from: newValue)
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("العملة")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)

                    Picker("العملة", selection: $draft.currency) {
                        ForEach(SupportedCurrency.allCases) { c in
                            Text(c.rawValue).tag(c.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(MoneyMindTheme.secondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }

            // Category selector
            VStack(alignment: .leading, spacing: 4) {
                Text("التصنيف")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textSecondary)

                Picker("التصنيف", selection: Binding(
                    get: { draft.categoryId ?? filteredCategories.first?.id ?? "" },
                    set: { newId in
                        draft.categoryId = newId
                        if let cat = categories.first(where: { $0.id == newId }) {
                            draft.categoryName = cat.nameAr
                        }
                    }
                )) {
                    ForEach(filteredCategories) { cat in
                        Label(cat.nameAr, systemImage: cat.icon).tag(cat.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(MoneyMindTheme.secondarySurface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            // Description
            VStack(alignment: .leading, spacing: 4) {
                Text("الوصف")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textSecondary)

                TextField("وصف العملية", text: $draft.description)
                    .font(.system(size: 14.5))
                    .padding(12)
                    .background(MoneyMindTheme.secondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            // Learn to Financial Memory toggle
            Toggle(isOn: $draft.rememberMerchant) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12))
                        .foregroundStyle(MoneyMindTheme.accent)
                    Text("حفظ هذا التصنيف في ذاكرتي المالية")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }
            }
            .tint(MoneyMindTheme.accent)
        }
        .appleCard(cornerRadius: 22, padding: 16)
        .onAppear {
            if let amt = draft.amount {
                amountText = amt.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", amt) : "\(amt)"
            }
        }
    }
}
