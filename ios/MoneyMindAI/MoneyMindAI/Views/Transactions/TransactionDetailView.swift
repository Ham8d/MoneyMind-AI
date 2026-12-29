import SwiftUI

struct TransactionDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let transaction: Transaction
    @State private var showingEditSheet = false
    @State private var showingDeleteConfirm = false
    @State private var isDeleting = false

    private var numberFormat: NumberDisplayFormat {
        appState.settings.displayNumberFormat
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Amount Hero
                    VStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color(hex: transaction.category?.colorHex ?? "#1A56DB").opacity(0.14))
                                .frame(width: 66, height: 66)

                            Image(systemName: transaction.category?.icon ?? "tag.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(Color(hex: transaction.category?.colorHex ?? "#1A56DB"))
                        }

                        Text(
                            CurrencyFormatter.format(
                                transaction.type == .income ? transaction.amount : -transaction.amount,
                                currency: transaction.currency,
                                numberFormat: numberFormat,
                                showSign: true,
                                masked: appState.isPrivacyModeEnabled
                            )
                        )
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(transaction.type == .income ? MoneyMindTheme.income : MoneyMindTheme.textPrimary)

                        Text(transaction.description)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .appleCard(cornerRadius: 26, padding: 24)

                    // Metadata Details
                    VStack(spacing: 14) {
                        detailRow(label: "النوع", value: transaction.type.titleAr)
                        Divider().overlay(MoneyMindTheme.hairline)
                        detailRow(label: "التصنيف", value: transaction.category?.nameAr ?? "غير مصنف")
                        Divider().overlay(MoneyMindTheme.hairline)
                        detailRow(label: "العملة", value: transaction.currency)
                        Divider().overlay(MoneyMindTheme.hairline)
                        detailRow(label: "التاريخ والوقت", value: DateHelpers.formatArabicDateTime(transaction.parsedDate, numberFormat: numberFormat))
                        Divider().overlay(MoneyMindTheme.hairline)
                        detailRow(label: "طريقة التسجيل", value: transaction.isVoiceRecorded ? "تسجيل صوتي AI" : "إدخال يدوي")

                        if let merchant = transaction.merchantName, !merchant.isEmpty {
                            Divider().overlay(MoneyMindTheme.hairline)
                            detailRow(label: "المتجر / المكان", value: merchant)
                        }

                        if let notes = transaction.notes, !notes.isEmpty {
                            Divider().overlay(MoneyMindTheme.hairline)
                            detailRow(label: "ملاحظات", value: notes)
                        }
                    }
                    .appleCard()

                    // Actions
                    HStack(spacing: 12) {
                        Button {
                            showingEditSheet = true
                        } label: {
                            Label("تعديل العملية", systemImage: "pencil")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(MoneyMindTheme.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Button(role: .destructive) {
                            showingDeleteConfirm = true
                        } label: {
                            Label("حذف", systemImage: "trash")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.expense)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(MoneyMindTheme.expenseSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isDeleting)
                    }
                }
                .padding(18)
            }
            .background(MoneyMindTheme.background.ignoresSafeArea())
            .navigationTitle("تفاصيل العملية")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .sheet(isPresented: $showingEditSheet) {
                TransactionEditorSheet(mode: .edit(transaction)) {
                    dismiss()
                }
            }
            .alert("حذف العملية؟", isPresented: $showingDeleteConfirm) {
                Button("حذف نهائياً", role: .destructive) {
                    Task {
                        isDeleting = true
                        try? await TransactionService.shared.deleteTransaction(id: transaction.id)
                        appState.notifyDataChanged()
                        dismiss()
                    }
                }
                Button("إلغاء", role: .cancel) {}
            } message: {
                Text("هل أنت متأكد من حذف هذه العملية نهائياً؟")
            }
        }
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(MoneyMindTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}
