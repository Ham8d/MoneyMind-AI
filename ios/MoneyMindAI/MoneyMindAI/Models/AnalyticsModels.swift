import Foundation

struct FinancialTotals: Codable, Equatable {
    let totalIncome: Double
    let totalExpense: Double
    let balance: Double
}

struct MonthSummary: Codable, Equatable {
    let income: Double
    let expense: Double
    let net: Double
    let transactionCount: Int
}

struct DailyActivityPoint: Codable, Identifiable, Equatable {
    let date: String
    let income: Double
    let expense: Double

    var id: String { date }
}

struct DashboardResponse: Codable, Equatable {
    let currency: String
    let totals: FinancialTotals
    let thisMonth: MonthSummary
    let recentTransactions: [Transaction]
    let activityChart: [DailyActivityPoint]
}

struct MonthlyComparison: Codable, Equatable {
    let currentMonthIncome: Double
    let currentMonthExpense: Double
    let previousMonthIncome: Double
    let previousMonthExpense: Double
    let expenseChangePercent: Double?
    let incomeChangePercent: Double?
}

struct MonthlyPoint: Codable, Identifiable, Equatable {
    let month: String
    let labelAr: String
    let income: Double
    let expense: Double
    let net: Double

    var id: String { month }
}

struct CategoryBreakdownItem: Codable, Identifiable, Equatable {
    let categoryId: String?
    let categoryNameAr: String
    let categoryNameEn: String
    let icon: String
    let colorHex: String
    let totalAmount: Double
    let transactionCount: Int
    let percentage: Double

    var id: String { categoryId ?? categoryNameAr }
}

struct AnalyticsResponse: Codable, Equatable {
    let currency: String
    let periodMonths: Int
    let monthlyComparison: MonthlyComparison
    let monthlySeries: [MonthlyPoint]
    let expenseByCategory: [CategoryBreakdownItem]
    let incomeByCategory: [CategoryBreakdownItem]
    let topSpendingCategories: [CategoryBreakdownItem]
}
