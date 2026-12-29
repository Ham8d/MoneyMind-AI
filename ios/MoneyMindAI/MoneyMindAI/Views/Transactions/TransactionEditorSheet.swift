import SwiftUI

struct TransactionEditorSheet: View {
    enum Mode {
        case create
        case edit(Transaction)
    }

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let mode: Mode
    var onSaved: (() -> Void)? = nil

    @State private var type: TransactionType = .expense
    @State private var amountText = ""
    @State private var currency = "IQD"
    @State private var selectedCategoryId: String = ""
    @State private var descriptionText = ""
    @State private var merchantName = ""
    @State private var date = Date()
    @State private var notes = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private let quickAmountsIQD: [(label: String, value: Int)] = [
        ("5 ألف", 5_000),
        ("10 ألف", 10_000),
        ("25 ألف", 25_000),
        ("50 ألف", 50_000),
        ("100 ألف", 100_000),
        ("250 ألف", 250_000)
    ]

    private var filteredCategories: [Category] {
        appState.categories.filter { $0.type == type }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("نوع العملية والمبلغ") {
                    Picker("النوع", selection: $type) {
                        Text("مصروف").tag(TransactionType.expense)
                        Text("إيراد").tag(TransactionType.income)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: type) { _, _ in
                        if !filteredCategories.contains(where: { $0.id == selectedCategoryId }) {
                            selectedCategoryId = filteredCategories.first?.id ?? ""
                        }
                    }

                    TextField("أدخل المبلغ (مثال: 25000)", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 22, weight: .bold, design: .rounded))

                    // Quick 1-tap IQD amount chips
                    if currency == "IQD" {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickAmountsIQD, id: \.value) { chip in
                                    Button {
                                        amountText = "\(chip.value)"
                                    } label: {
                                        Text(chip.label)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(MoneyMindTheme.accent)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(MoneyMindTheme.accentSoft)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    Picker("العملة", selection: $currency) {
                        ForEach(SupportedCurrency.allCases) { item in
                            Text(item.nameAr).tag(item.rawValue)
                        }
                    }
                }

                Section("التفاصيل") {
                    if !filteredCategories.isEmpty {
                        Picker("التصنيف", selection: $selectedCategoryId) {
                            ForEach(filteredCategories) { cat in
                                Label(cat.nameAr, systemImage: cat.icon).tag(cat.id)
                            }
                        }
                    }

                    TextField("وصف العملية (مثال: غداء، بنزين، راتب)", text: $descriptionText)
                    TextField("اسم المتجر أو المكان (اختياري)", text: $merchantName)
                    DatePicker("التاريخ والوقت", selection: $date)
                    TextField("ملاحظات إضافية (اختياري)", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(MoneyMindTheme.expense)
                            .font(.system(size: 13.5, weight: .medium))
                    }
                }

                Section {
                    Button {
                        Task { await save() }
                    } label: {
                        HStack {
                            Spacer()
                            if isSaving {
                                ProgressView()
                            } else {
                                Text(isEditMode ? "حفظ التعديلات" : "إضافة العملية")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            Spacer()
                        }
                    }
                    .disabled(isSaving)
                }
            }
            .navigationTitle(isEditMode ? "تعديل العملية" : "إضافة عملية يدوية")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSaving ? "..." : "حفظ") {
                        Task { await save() }
                    }
                    .fontWeight(.bold)
                    .disabled(isSaving)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("تم") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear(perform: populateInitialValues)
        }
    }

    private var isEditMode: Bool {
        if case .edit = mode { return true }
        return false
    }

    private func populateInitialValues() {
        switch mode {
        case .create:
            currency = appState.settings.defaultCurrency
            selectedCategoryId = filteredCategories.first?.id ?? ""
        case .edit(let tx):
            type = tx.type
            amountText = tx.amount.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", tx.amount) : "\(tx.amount)"
            currency = tx.currency
            let validCats = appState.categories.filter { $0.type == tx.type }
            if let cid = tx.category?.id, validCats.contains(where: { $0.id == cid }) {
                selectedCategoryId = cid
            } else {
                selectedCategoryId = validCats.first?.id ?? ""
            }
            descriptionText = tx.description
            merchantName = tx.merchantName ?? ""
            date = tx.parsedDate
            notes = tx.notes ?? ""
        }
    }

    private func save() async {
        errorMessage = nil
        guard let amount = ArabicNumberConverter.parseDouble(from: amountText), amount > 0 else {
            errorMessage = "يرجى إدخال مبلغ صحيح أكبر من صفر"
            return
        }

        let selectedCategoryName = filteredCategories.first(where: { $0.id == selectedCategoryId })?.nameAr
        let rawDesc = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDesc = rawDesc.isEmpty
            ? (selectedCategoryName ?? (type == .income ? "إيراد عام" : "مصروف عام"))
            : rawDesc

        isSaving = true
        defer { isSaving = false }

        let catId = selectedCategoryId.isEmpty ? nil : selectedCategoryId
        let cleanMerchant = merchantName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            switch mode {
            case .create:
                _ = try await TransactionService.shared.createTransaction(
                    CreateTransactionPayload(
                        type: type,
                        amount: amount,
                        currency: currency,
                        categoryId: catId,
                        description: cleanDesc,
                        merchantName: cleanMerchant.isEmpty ? nil : cleanMerchant,
                        transactionDate: DateHelpers.toISOString(date),
                        notes: cleanNotes.isEmpty ? nil : cleanNotes
                    )
                )
            case .edit(let tx):
                _ = try await TransactionService.shared.updateTransaction(
                    id: tx.id,
                    payload: UpdateTransactionPayload(
                        type: type,
                        amount: amount,
                        currency: currency,
                        categoryId: catId,
                        description: cleanDesc,
                        merchantName: cleanMerchant.isEmpty ? nil : cleanMerchant,
                        transactionDate: DateHelpers.toISOString(date),
                        notes: cleanNotes.isEmpty ? nil : cleanNotes
                    )
                )
            }
            appState.notifyDataChanged()
            let savedExpense = (type == .expense)
            onSaved?()
            dismiss()
            if savedExpense {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    appState.checkBudgetLimitWarning()
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
