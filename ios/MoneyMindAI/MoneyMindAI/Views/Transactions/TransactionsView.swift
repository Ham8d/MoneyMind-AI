import SwiftUI

struct TransactionsView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = TransactionsViewModel()
    @State private var selectedTransaction: Transaction?
    @State private var showingAddSheet = false

    private var numberFormat: NumberDisplayFormat {
        appState.settings.displayNumberFormat
    }

    var body: some View {
        @Bindable var viewModel = self.viewModel
        NavigationStack {
            VStack(spacing: 0) {
                // Filter bar
                filterControls
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                if viewModel.isLoading && viewModel.transactions.isEmpty {
                    Spacer()
                    ProgressView("جاري تحميل العمليات...")
                    Spacer()
                } else if viewModel.transactions.isEmpty {
                    ScrollView {
                        EmptyStateView(
                            icon: "doc.text.magnifyingglass",
                            title: "لا توجد عمليات مطابقة",
                            subtitle: "أضف عملية يدوياً أو بالصوت، أو جرّب تغيير الفلاتر",
                            actionTitle: "إضافة عملية يدوية"
                        ) {
                            showingAddSheet = true
                        }
                        .padding(.top, 40)
                    }
                } else {
                    List {
                        ForEach(viewModel.groupedByDay, id: \.date) { group in
                            Section {
                                ForEach(group.items) { tx in
                                    Button {
                                        selectedTransaction = tx
                                    } label: {
                                        TransactionRowView(
                                            transaction: tx,
                                            numberFormat: numberFormat,
                                            isPrivacyMode: appState.isPrivacyModeEnabled
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        Button(role: .destructive) {
                                            Task { await viewModel.deleteTransaction(tx, appState: appState) }
                                        } label: {
                                            Label("حذف", systemImage: "trash")
                                        }
                                    }
                                }
                            } header: {
                                Text(group.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(LiquidGlassBackground())
            .navigationTitle("العمليات")
            .searchable(text: $viewModel.searchText, prompt: "ابحث بالوصف أو المتجر أو التصنيف...")
            .onChange(of: viewModel.searchText) { _, _ in
                Task { await viewModel.load() }
            }
            .onChange(of: viewModel.selectedType) { _, _ in
                Task { await viewModel.load() }
            }
            .onChange(of: viewModel.selectedCategoryId) { _, _ in
                Task { await viewModel.load() }
            }
            .onChange(of: viewModel.selectedDateRange) { _, _ in
                Task { await viewModel.load() }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 18))
                            Text("إضافة")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundStyle(MoneyMindTheme.accent)
                    }
                }
            }
            .refreshable {
                await viewModel.load()
            }
            .task(id: appState.dataRefreshTrigger) {
                await viewModel.load()
            }
            .sheet(item: $selectedTransaction) { tx in
                TransactionDetailView(transaction: tx)
            }
            .sheet(isPresented: $showingAddSheet) {
                TransactionEditorSheet(mode: .create)
            }
        }
    }

    private var filterControls: some View {
        VStack(spacing: 10) {
            // Type segmented filter
            HStack(spacing: 8) {
                filterPill(title: "الكل", isSelected: viewModel.selectedType == nil) {
                    viewModel.selectedType = nil
                }
                filterPill(title: "المصروفات", isSelected: viewModel.selectedType == .expense) {
                    viewModel.selectedType = .expense
                }
                filterPill(title: "الإيرادات", isSelected: viewModel.selectedType == .income) {
                    viewModel.selectedType = .income
                }
                Spacer()
            }

            // Date & Category dropdown chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Menu {
                        ForEach(DateRangeFilter.allCases) { range in
                            Button {
                                viewModel.selectedDateRange = range
                            } label: {
                                if viewModel.selectedDateRange == range {
                                    Label(range.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(range.rawValue)
                                }
                            }
                        }
                    } label: {
                        chipLabel(
                            icon: "calendar",
                            text: viewModel.selectedDateRange.rawValue,
                            active: viewModel.selectedDateRange != .all
                        )
                    }

                    Menu {
                        Button("كل التصنيفات") {
                            viewModel.selectedCategoryId = nil
                        }
                        ForEach(appState.categories) { cat in
                            Button {
                                viewModel.selectedCategoryId = cat.id
                            } label: {
                                Label(cat.nameAr, systemImage: cat.icon)
                            }
                        }
                    } label: {
                        let catTitle = appState.categories.first(where: { $0.id == viewModel.selectedCategoryId })?.nameAr ?? "كل التصنيفات"
                        chipLabel(
                            icon: "tag",
                            text: catTitle,
                            active: viewModel.selectedCategoryId != nil
                        )
                    }

                    if viewModel.selectedType != nil || viewModel.selectedCategoryId != nil || viewModel.selectedDateRange != .all || !viewModel.searchText.isEmpty {
                        Button("مسح الفلاتر") {
                            Task { await viewModel.clearFilters() }
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(MoneyMindTheme.expense)
                        .padding(.horizontal, 10)
                    }
                }
            }
        }
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: {
            AppPreferences.triggerImpact(.light)
            action()
        }) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? .white : MoneyMindTheme.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? AnyShapeStyle(MoneyMindTheme.aiGradient) : AnyShapeStyle(.ultraThinMaterial))
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(isSelected ? AnyShapeStyle(Color.white.opacity(0.35)) : AnyShapeStyle(MoneyMindTheme.glassRimGradient), lineWidth: 1.1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func chipLabel(icon: String, text: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
            Text(text)
                .font(.system(size: 12.5, weight: .semibold))
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(active ? MoneyMindTheme.accent : MoneyMindTheme.textSecondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlassPill(tint: active ? MoneyMindTheme.accent : MoneyMindTheme.textSecondary)
        .contentShape(Capsule())
    }
}
