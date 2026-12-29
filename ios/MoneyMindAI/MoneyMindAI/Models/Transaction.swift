import Foundation

struct TransactionCategorySummary: Codable, Equatable, Hashable {
    let id: String
    let nameAr: String
    let nameEn: String
    let icon: String
    let colorHex: String
}

struct Transaction: Codable, Identifiable, Equatable {
    let id: String
    let type: TransactionType
    let amount: Double
    let currency: String
    let description: String
    let merchantName: String?
    let transactionDate: String
    let source: String
    let voiceSessionId: String?
    let notes: String?
    let category: TransactionCategorySummary?
    let createdAt: String
    let updatedAt: String

    var parsedDate: Date {
        DateHelpers.parseISO(transactionDate)
    }

    var isVoiceRecorded: Bool {
        source == "voice"
    }
}

struct TransactionsListResponse: Codable {
    let items: [Transaction]
    let total: Int
}

struct TransactionSingleResponse: Codable {
    let transaction: Transaction
}

struct CreateTransactionPayload: Codable {
    let type: TransactionType
    let amount: Double
    let currency: String
    let categoryId: String?
    let description: String
    let merchantName: String?
    let transactionDate: String
    let notes: String?
}

struct UpdateTransactionPayload: Codable {
    let type: TransactionType?
    let amount: Double?
    let currency: String?
    let categoryId: String?
    let description: String?
    let merchantName: String?
    let transactionDate: String?
    let notes: String?
}
