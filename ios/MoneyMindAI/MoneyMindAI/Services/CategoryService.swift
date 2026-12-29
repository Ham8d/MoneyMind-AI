import Foundation

final class CategoryService {
    static let shared = CategoryService()
    private init() {}

    private struct CreateCategoryPayload: Encodable {
        let nameAr: String
        let nameEn: String
        let type: TransactionType
        let icon: String
        let colorHex: String
    }

    func fetchCategories(type: TransactionType? = nil) async throws -> [Category] {
        var items: [URLQueryItem] = []
        if let type {
            items.append(URLQueryItem(name: "type", value: type.rawValue))
        }
        let response: CategoriesListResponse = try await APIClient.shared.request(
            path: APIEndpoints.categories,
            queryItems: items.isEmpty ? nil : items
        )
        return response.items
    }

    func createCategory(nameAr: String, type: TransactionType, icon: String = "tag.fill", colorHex: String = "#1A56DB") async throws -> Category {
        let response: CategorySingleResponse = try await APIClient.shared.request(
            path: APIEndpoints.categories,
            method: "POST",
            body: CreateCategoryPayload(
                nameAr: nameAr,
                nameEn: nameAr,
                type: type,
                icon: icon,
                colorHex: colorHex
            )
        )
        return response.category
    }
}
