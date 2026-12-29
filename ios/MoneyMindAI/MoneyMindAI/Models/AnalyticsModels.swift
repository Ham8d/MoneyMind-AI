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

struct BudgetStatusSummary: Equatable {
    let currency: String
    let weeklySpent: Double
    let weeklyLimit: Double
    let monthlySpent: Double
    let monthlyLimit: Double

    var hasWeeklyLimit: Bool { weeklyLimit > 0 }
    var hasMonthlyLimit: Bool { monthlyLimit > 0 }
    var hasAnyLimit: Bool { hasWeeklyLimit || hasMonthlyLimit }

    var isWeeklyExceeded: Bool { hasWeeklyLimit && weeklySpent > weeklyLimit }
    var isMonthlyExceeded: Bool { hasMonthlyLimit && monthlySpent > monthlyLimit }
    var isAnyExceeded: Bool { isWeeklyExceeded || isMonthlyExceeded }

    var weeklyExcess: Double { max(0, weeklySpent - weeklyLimit) }
    var monthlyExcess: Double { max(0, monthlySpent - monthlyLimit) }

    func warningMessage(numberFormat: NumberDisplayFormat) -> String? {
        guard isAnyExceeded else { return nil }
        let fmt: (Double) -> String = { CurrencyFormatter.format($0, currency: currency, numberFormat: numberFormat) }
        var lines: [String] = []
        if isWeeklyExceeded {
            lines.append("• تجاوزت الحد الأسبوعي (\(fmt(weeklyLimit)))! صرفت \(fmt(weeklySpent)) بزيادة \(fmt(weeklyExcess)).")
        }
        if isMonthlyExceeded {
            lines.append("• تجاوزت الحد الشهري (\(fmt(monthlyLimit)))! صرفت \(fmt(monthlySpent)) بزيادة \(fmt(monthlyExcess)).")
        }
        return lines.joined(separator: "\n")
    }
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
