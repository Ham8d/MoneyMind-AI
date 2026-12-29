import Foundation

struct AssistantPeriodStats: Codable, Equatable {
    let income: Double
    let expense: Double
    let transactionCount: Int
}

struct AssistantAllTimeStats: Codable, Equatable {
    let totalIncome: Double
    let totalExpense: Double
    let balance: Double
    let transactionCount: Int
}

struct AssistantMatchedCategory: Codable, Equatable {
    let categoryNameAr: String
    let thisWeekExpense: Double
    let thisMonthExpense: Double
    let allTimeExpense: Double
    let transactionCountThisMonth: Int
}

struct AssistantComputedMetrics: Codable, Equatable {
    let currency: String
    let allTime: AssistantAllTimeStats
    let thisWeek: AssistantPeriodStats
    let thisMonth: AssistantPeriodStats
    let lastMonth: AssistantPeriodStats
    let monthExpenseDelta: Double
    let monthExpenseDeltaPercent: Double?
    let matchedCategoryQuery: AssistantMatchedCategory?
}

struct AssistantMessage: Codable, Identifiable, Equatable {
    let id: String
    let role: String // "user" | "assistant"
    let content: String
    let computedMetrics: AssistantComputedMetrics?
    let createdAt: String

    var isUser: Bool { role == "user" }
}

struct AssistantHistoryResponse: Codable {
    let items: [AssistantMessage]
}

struct SendAssistantMessageResponse: Codable {
    let userMessage: AssistantMessage
    let assistantMessage: AssistantMessage
    let usedAIModel: String
}
