import SwiftUI

struct CategoriesManagerView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedType: TransactionType = .expense
    @State private var showAddSheet = false
    @State private var newName = ""
    @State private var newIcon = "tag.fill"
    @State private var newColorHex = "#1A56DB"
    @State private var errorMessage: String?

    private let iconOptions = [
        "fork.knife", "fuelpump.fill", "bag.fill", "cart.fill",
        "house.fill", "cross.case.fill", "cup.and.saucer.fill", "book.fill",
        "wifi", "car.fill", "airplane", "gamecontroller.fill",
        "banknote.fill", "briefcase.fill", "gift.fill", "star.fill",
        "bolt.fill", "heart.fill", "graduationcap.fill", "tag.fill"
    ]

    private let colorOptions = [
        "#1A56DB", "#0EA5E9", "#10B981", "#F97316",
        "#EF4444", "#EC4899", "#8B5CF6", "#6366F1",
        "#14B8A6", "#F59E0B"
    ]

    private var filteredCategories: [Category] {
        appState.categories.filter { $0.type == selectedType }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("النوع", selection: $selectedType) {
                    Text("تصنيفات المصروفات").tag(TransactionType.expense)
                    Text("تصنيفات الإيرادات").tag(TransactionType.income)
                }
                .pickerStyle(.segmented)

                VStack(spacing: 10) {
                    ForEach(filteredCategories) { cat in
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color(hex: cat.colorHex).opacity(0.15))
                                    .frame(width: 42, height: 42)
                                Image(systemName: cat.icon)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color(hex: cat.colorHex))
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(cat.nameAr)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text(cat.isDefault ? "تصنيف افتراضي" : "تصنيف مخصص")
                                    .font(.system(size: 12))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }

                            Spacer()

                            Circle()
                                .fill(Color(hex: cat.colorHex))
                                .frame(width: 10, height: 10)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .liquidGlassCard(cornerRadius: 18, padding: 0)
                    }
                }
            }
            .padding(18)
        }
        .background(LiquidGlassBackground())
        .navigationTitle("إدارة التصنيفات")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newName = ""
                    errorMessage = nil
                    showAddSheet = true
                } label: {
                    Label("إضافة", systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.accent)
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("اسم التصنيف الجديد")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                            TextField("مثال: اشتراكات، سفر، صيانة...", text: $newName)
                                .padding(13)
                                .background(MoneyMindTheme.secondarySurface)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("اختر اللون")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                                ForEach(colorOptions, id: \.self) { hex in
                                    Button {
                                        newColorHex = hex
                                        AppPreferences.triggerImpact(.light)
                                    } label: {
                                        Circle()
                                            .fill(Color(hex: hex))
                                            .frame(width: 36, height: 36)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.white, lineWidth: newColorHex == hex ? 3 : 0)
                                                    .padding(2)
                                            )
                                            .shadow(color: Color(hex: hex).opacity(0.35), radius: newColorHex == hex ? 6 : 2)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("اختر الأيقونة")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 10) {
                                ForEach(iconOptions, id: \.self) { icon in
                                    Button {
                                        newIcon = icon
                                        AppPreferences.triggerImpact(.light)
                                    } label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(newIcon == icon ? Color(hex: newColorHex) : MoneyMindTheme.secondarySurface)
                                                .frame(height: 46)
                                            Image(systemName: icon)
                                                .font(.system(size: 18, weight: .semibold))
                                                .foregroundStyle(newIcon == icon ? .white : MoneyMindTheme.textPrimary)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        if let error = errorMessage {
                            Text(error)
                                .font(.system(size: 13))
                                .foregroundStyle(MoneyMindTheme.expense)
                        }
                    }
                    .padding(18)
                }
                .background(LiquidGlassBackground())
                .navigationTitle("تصنيف جديد")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("إلغاء") { showAddSheet = false }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("حفظ") {
                            Task { await saveNewCategory() }
                        }
                        .fontWeight(.bold)
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func saveNewCategory() async {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return }
        do {
            _ = try await CategoryService.shared.createCategory(
                nameAr: trimmed,
                type: selectedType,
                icon: newIcon,
                colorHex: newColorHex
            )
            await appState.reloadCategories()
            AppPreferences.triggerSuccess()
            showAddSheet = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
