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

                    TextField("المبلغ (يدعم الأرقام العربية والإنجليزية)", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 20, weight: .bold, design: .rounded))

                    Picker("العملة", selection: $currency) {
                        ForEach(SupportedCurrency.allCases) { item in
                            Text(item.nameAr).tag(item.rawValue)
                        }
                    }
                }

                Section("التفاصيل") {
                    Picker("التصنيف", selection: $selectedCategoryId) {
                        ForEach(filteredCategories) { cat in
                            Label(cat.nameAr, systemImage: cat.icon).tag(cat.id)
                        }
                    }

                    TextField("وصف العملية", text: $descriptionText)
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
            }
            .navigationTitle(isEditMode ? "تعديل العملية" : "إضافة عملية جديدة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSaving ? "جاري الحفظ..." : "حفظ") {
                        Task { await save() }
                    }
                    .fontWeight(.bold)
                    .disabled(isSaving)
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
            selectedCategoryId = tx.category?.id ?? filteredCategories.first?.id ?? ""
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
        let cleanDesc = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanDesc.isEmpty else {
            errorMessage = "يرجى إدخال وصف للعملية"
            return
        }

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
            onSaved?()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
