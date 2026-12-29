import Foundation
import Observation

enum DateRangeFilter: String, CaseIterable, Identifiable {
    case all = "الكل"
    case today = "اليوم"
    case thisWeek = "هذا الأسبوع"
    case thisMonth = "هذا الشهر"
    case lastMonth = "الشهر الماضي"

    var id: String { rawValue }

    func dateBounds() -> (from: Date?, to: Date?) {
        let cal = Calendar.current
        let now = Date()
        switch self {
        case .all:
            return (nil, nil)
        case .today:
            return (cal.startOfDay(for: now), now)
        case .thisWeek:
            let start = cal.date(byAdding: .day, value: -7, to: now)
            return (start, now)
        case .thisMonth:
            let comps = cal.dateComponents([.year, .month], from: now)
            return (cal.date(from: comps), now)
        case .lastMonth:
            let comps = cal.dateComponents([.year, .month], from: now)
            guard let startOfThisMonth = cal.date(from: comps),
                  let startOfLastMonth = cal.date(byAdding: .month, value: -1, to: startOfThisMonth) else {
                return (nil, nil)
            }
            return (startOfLastMonth, startOfThisMonth)
        }
    }
}

@MainActor
@Observable
final class TransactionsViewModel {
    var transactions: [Transaction] = []
    var totalCount = 0
    var searchText = ""
    var selectedType: TransactionType? = nil
    var selectedCategoryId: String? = nil
    var selectedDateRange: DateRangeFilter = .all
    var isLoading = false
    var errorMessage: String?

    var groupedByDay: [(title: String, date: Date, items: [Transaction])] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: transactions) { tx in
            cal.startOfDay(for: tx.parsedDate)
        }
        return grouped
            .map { (day, items) in
                (title: DateHelpers.relativeDayHeader(day), date: day, items: items)
            }
            .sorted { $0.date > $1.date }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let bounds = selectedDateRange.dateBounds()
        do {
            let response = try await TransactionService.shared.fetchTransactions(
                search: searchText,
                type: selectedType,
                categoryId: selectedCategoryId,
                fromDate: bounds.from,
                toDate: bounds.to
            )
            transactions = response.items
            totalCount = response.total
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteTransaction(_ transaction: Transaction, appState: AppState) async {
        do {
            try await TransactionService.shared.deleteTransaction(id: transaction.id)
            transactions.removeAll { $0.id == transaction.id }
            totalCount = max(0, totalCount - 1)
            appState.notifyDataChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearFilters() async {
        searchText = ""
        selectedType = nil
        selectedCategoryId = nil
        selectedDateRange = .all
        await load()
    }
}
