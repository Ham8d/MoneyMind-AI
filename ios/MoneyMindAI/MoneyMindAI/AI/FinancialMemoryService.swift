import Foundation

final class FinancialMemoryService {
    static let shared = FinancialMemoryService()
    private init() {}

    private struct CreateMemoryPayload: Encodable {
        let memoryType: String
        let keyPhrase: String
        let valueJson: [String: String]
        let confidence: Double
    }

    func fetchMemories() async throws -> [FinancialMemory] {
        let response: FinancialMemoriesResponse = try await APIClient.shared.request(path: APIEndpoints.memories)
        return response.items
    }

    func saveMerchantRule(phrase: String, category: Category) async throws -> FinancialMemory {
        let response: FinancialMemorySingleResponse = try await APIClient.shared.request(
            path: APIEndpoints.memories,
            method: "POST",
            body: CreateMemoryPayload(
                memoryType: "merchant_category",
                keyPhrase: phrase,
                valueJson: [
                    "categoryId": category.id,
                    "categoryName": category.nameAr,
                    "type": category.type.rawValue
                ],
                confidence: 1.0
            )
        )
        return response.memory
    }

    func deleteMemory(id: String) async throws {
        let _: SuccessResponse = try await APIClient.shared.request(
            path: APIEndpoints.memory(id),
            method: "DELETE"
        )
    }
}
