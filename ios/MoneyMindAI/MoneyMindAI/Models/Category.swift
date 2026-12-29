import Foundation

enum TransactionType: String, Codable, CaseIterable, Identifiable {
    case expense = "expense"
    case income = "income"

    var id: String { rawValue }

    var titleAr: String {
        switch self {
        case .expense: return "مصروف"
        case .income: return "إيراد"
        }
    }
}

struct Category: Codable, Identifiable, Hashable {
    let id: String
    let nameAr: String
    let nameEn: String
    let type: TransactionType
    let icon: String
    let colorHex: String
    let isDefault: Bool
    let createdAt: String?
}

struct CategoriesListResponse: Codable {
    let items: [Category]
}

struct CategorySingleResponse: Codable {
    let category: Category
}
