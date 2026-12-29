import Foundation

final class TransactionService {
    static let shared = TransactionService()
    private init() {}

    func fetchTransactions(
        search: String? = nil,
        type: TransactionType? = nil,
        categoryId: String? = nil,
        fromDate: Date? = nil,
        toDate: Date? = nil,
        limit: Int = 100,
        offset: Int = 0
    ) async throws -> TransactionsListResponse {
        if APIConfig.isLocalMode {
            return try await MainActor.run {
                try LocalFinanceStore.shared.fetchTransactions(
                    search: search,
                    type: type,
                    categoryId: categoryId,
                    fromDate: fromDate,
                    toDate: toDate
                )
            }
        }

        var items: [URLQueryItem] = [
            URLQueryItem(name: "limit", value: "\(limit)"),
            URLQueryItem(name: "offset", value: "\(offset)")
        ]
        if let search, !search.trimmingCharacters(in: .whitespaces).isEmpty {
            items.append(URLQueryItem(name: "search", value: search))
        }
        if let type {
            items.append(URLQueryItem(name: "type", value: type.rawValue))
        }
        if let categoryId {
            items.append(URLQueryItem(name: "categoryId", value: categoryId))
        }
        if let fromDate {
            items.append(URLQueryItem(name: "fromDate", value: DateHelpers.toISOString(fromDate)))
        }
        if let toDate {
            items.append(URLQueryItem(name: "toDate", value: DateHelpers.toISOString(toDate)))
        }

        return try await APIClient.shared.request(
            path: APIEndpoints.transactions,
            queryItems: items
        )
    }

    func createTransaction(_ payload: CreateTransactionPayload) async throws -> Transaction {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.createTransaction(payload) }
        }
        let response: TransactionSingleResponse = try await APIClient.shared.request(
            path: APIEndpoints.transactions,
            method: "POST",
            body: payload
        )
        return response.transaction
    }

    func updateTransaction(id: String, payload: UpdateTransactionPayload) async throws -> Transaction {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.updateTransaction(id: id, payload: payload) }
        }
        let response: TransactionSingleResponse = try await APIClient.shared.request(
            path: APIEndpoints.transaction(id),
            method: "PATCH",
            body: payload
        )
        return response.transaction
    }

    func deleteTransaction(id: String) async throws {
        if APIConfig.isLocalMode {
            try await MainActor.run { try LocalFinanceStore.shared.deleteTransaction(id: id) }
            return
        }
        let _: SuccessResponse = try await APIClient.shared.request(
            path: APIEndpoints.transaction(id),
            method: "DELETE"
        )
    }
}
