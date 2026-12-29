import Foundation

struct FinancialMemoryValue: Codable, Equatable {
    let categoryId: String?
    let categoryName: String?
    let type: String?
    let currency: String?
}

struct FinancialMemory: Codable, Identifiable, Equatable {
    let id: String
    let memoryType: String
    let keyPhrase: String
    let valueJson: FinancialMemoryValue
    let confidence: Double
    let usageCount: Int
    let lastUsedAt: String
    let createdAt: String

    var memoryTypeTitleAr: String {
        switch memoryType {
        case "merchant_category": return "متجر / مكان"
        case "category_preference": return "تفضيل تصنيف"
        case "correction": return "تصحيح متعلم"
        case "amount_style": return "أسلوب مبالغ"
        case "recording_preference": return "تفضيل تسجيل"
        default: return "ذاكرة مالية"
        }
    }
}

struct FinancialMemoriesResponse: Codable {
    let items: [FinancialMemory]
}

struct FinancialMemorySingleResponse: Codable {
    let memory: FinancialMemory
}
