import SwiftUI

struct FinancialMemoryView: View {
    @Environment(AppState.self) private var appState
    @Bindable var viewModel: SettingsViewModel

    @State private var showingAddRule = false
    @State private var phrase = ""
    @State private var selectedCategoryId = ""

    var body: some View {
        List {
            Section {
                Text("يتعلم MoneyMind AI تفضيلاتك وأسماء المتاجر والأماكن الخاصة بك بشكل معزول تماماً عن باقي المستخدمين.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
            }

            Section("القواعد المحفوظة (\(viewModel.memories.count))") {
                if viewModel.memories.isEmpty {
                    Text("لا توجد قواعد محفوظة بعد. أضف قاعدة مثل «مطعم أبو علي» ← «المطاعم والطعام» أو عدّل تصنيف عملية صوتية ليتعلمها النظام تلقائياً.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(viewModel.memories) { memory in
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(MoneyMindTheme.accentSoft)
                                    .frame(width: 38, height: 38)
                                Image(systemName: "brain.head.profile")
                                    .foregroundStyle(MoneyMindTheme.accent)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(memory.keyPhrase)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)

                                HStack(spacing: 6) {
                                    Text(memory.valueJson.categoryName ?? "تفضيل")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(MoneyMindTheme.accent)
                                    Text("•")
                                        .foregroundStyle(MoneyMindTheme.textTertiary)
                                    Text(memory.memoryTypeTitleAr)
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                            }

                            Spacer()

                            Text("×\(memory.usageCount)")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(MoneyMindTheme.textTertiary)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteMemory(memory) }
                            } label: {
                                Label("حذف", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("الذاكرة المالية الذكية")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    selectedCategoryId = appState.categories.first?.id ?? ""
                    showingAddRule = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(MoneyMindTheme.accent)
                }
            }
        }
        .task {
            await viewModel.loadMemories()
        }
        .sheet(isPresented: $showingAddRule) {
            NavigationStack {
                Form {
                    Section("اسم المتجر أو الكلمة المفتاحية") {
                        TextField("مثال: مطعم أبو علي", text: $phrase)
                    }
                    Section("التصنيف المرتبط") {
                        if !appState.categories.isEmpty {
                            Picker("التصنيف", selection: $selectedCategoryId) {
                                ForEach(appState.categories) { cat in
                                    Label(cat.nameAr, systemImage: cat.icon).tag(cat.id)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("إضافة ذاكرة مالية")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("إلغاء") { showingAddRule = false }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("حفظ") {
                            let targetCat = appState.categories.first(where: { $0.id == selectedCategoryId }) ?? appState.categories.first
                            if let cat = targetCat {
                                Task {
                                    await viewModel.addMemoryRule(phrase: phrase, category: cat)
                                    phrase = ""
                                    showingAddRule = false
                                }
                            }
                        }
                        .fontWeight(.bold)
                        .disabled(phrase.trimmingCharacters(in: .whitespaces).count < 2 || appState.categories.isEmpty)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}
