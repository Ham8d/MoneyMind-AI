import SwiftUI

struct DraftTransactionReviewCard: View {
    let draft: VoiceDraftTransaction
    let categories: [Category]
    let onUpdate: (VoiceDraftTransaction) -> Void
    let onDelete: () -> Void

    @State private var amountText: String = ""
    @State private var descriptionText: String = ""
    @State private var selectedType: TransactionType = .expense
    @State private var selectedCurrency: String = "IQD"
    @State private var selectedCategoryId: String = ""
    @State private var rememberMerchant: Bool = true

    private var filteredCategories: [Category] {
        categories.filter { $0.type == selectedType }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top bar: type toggle + memory badge + delete
            HStack {
                Picker("النوع", selection: $selectedType) {
                    Text("مصروف").tag(TransactionType.expense)
                    Text("إيراد").tag(TransactionType.income)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
                .onChange(of: selectedType) { _, newType in
                    let validCats = categories.filter { $0.type == newType }
                    if !validCats.contains(where: { $0.id == selectedCategoryId }) {
                        selectedCategoryId = validCats.first?.id ?? ""
                    }
                    syncChanges()
                }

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
                .buttonStyle(.plain)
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
                        .onChange(of: amountText) { _, _ in syncChanges() }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("العملة")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)

                    Picker("العملة", selection: $selectedCurrency) {
                        ForEach(SupportedCurrency.allCases) { c in
                            Text(c.rawValue).tag(c.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(MoneyMindTheme.secondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .onChange(of: selectedCurrency) { _, _ in syncChanges() }
                }
            }

            // Quick IQD presets + x1000 helper for instant 1-tap adjustment
            if selectedCurrency == "IQD" {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if let currentVal = ArabicNumberConverter.parseDouble(from: amountText), currentVal > 0, currentVal < 1000 {
                            Button {
                                AppPreferences.triggerImpact(.medium)
                                let multiplied = currentVal * 1000
                                amountText = String(format: "%.0f", multiplied)
                                syncChanges()
                            } label: {
                                Text("× 1,000 (\(Int(currentVal * 1000)))")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(MoneyMindTheme.aiGradient)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        ForEach([5000, 10000, 25000, 50000, 100000, 250000], id: \.self) { preset in
                            Button {
                                AppPreferences.triggerImpact(.light)
                                amountText = "\(preset)"
                                syncChanges()
                            } label: {
                                Text("\(preset / 1000) ألف")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.accent)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .liquidGlassPill(tint: MoneyMindTheme.accent)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Category selector
            if !filteredCategories.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("التصنيف")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)

                    Picker("التصنيف", selection: $selectedCategoryId) {
                        ForEach(filteredCategories) { cat in
                            Label(cat.nameAr, systemImage: cat.icon).tag(cat.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(MoneyMindTheme.secondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .onChange(of: selectedCategoryId) { _, _ in syncChanges() }
                }
            }

            // Description
            VStack(alignment: .leading, spacing: 4) {
                Text("الوصف")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textSecondary)

                TextField("وصف العملية", text: $descriptionText)
                    .font(.system(size: 14.5))
                    .padding(12)
                    .background(MoneyMindTheme.secondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .onChange(of: descriptionText) { _, _ in syncChanges() }
            }

            // Learn to Financial Memory toggle
            Toggle(isOn: $rememberMerchant) {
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
            .onChange(of: rememberMerchant) { _, _ in syncChanges() }
        }
        .appleCard(cornerRadius: 22, padding: 16)
        .onAppear(perform: loadFromDraft)
    }

    private func loadFromDraft() {
        selectedType = draft.type
        selectedCurrency = draft.currency
        descriptionText = draft.description
        rememberMerchant = draft.rememberMerchant
        if let amt = draft.amount {
            amountText = amt.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", amt) : "\(amt)"
        } else {
            amountText = ""
        }
        let validCats = categories.filter { $0.type == draft.type }
        if let cid = draft.categoryId, validCats.contains(where: { $0.id == cid }) {
            selectedCategoryId = cid
        } else {
            selectedCategoryId = validCats.first?.id ?? ""
        }
    }

    private func syncChanges() {
        var updated = draft
        updated.type = selectedType
        updated.amount = ArabicNumberConverter.parseDouble(from: amountText)
        updated.currency = selectedCurrency
        updated.categoryId = selectedCategoryId.isEmpty ? nil : selectedCategoryId
        if let cat = categories.first(where: { $0.id == selectedCategoryId }) {
            updated.categoryName = cat.nameAr
        }
        updated.description = descriptionText
        updated.rememberMerchant = rememberMerchant
        onUpdate(updated)
    }
}
