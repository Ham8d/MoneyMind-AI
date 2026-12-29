import Foundation

struct VoiceDraftTransaction: Codable, Identifiable, Equatable {
    let tempId: String
    var type: TransactionType
    var amount: Double?
    var currency: String
    var categoryId: String?
    var categoryName: String
    var description: String
    var merchantName: String?
    var transactionDate: String
    var confidence: Double
    var matchedMemoryId: String?

    // Local UI editing state
    var rememberMerchant: Bool = true

    var id: String { tempId }

    enum CodingKeys: String, CodingKey {
        case tempId, type, amount, currency, categoryId, categoryName
        case description, merchantName, transactionDate, confidence, matchedMemoryId
    }
}

struct VoiceSession: Codable, Identifiable, Equatable {
    let id: String
    let transcript: String
    let languageDetected: String
    var drafts: [VoiceDraftTransaction]
    let needsClarification: Bool
    let clarificationQuestion: String?
    let status: String
    let durationSeconds: Double?
    let createdAt: String
    let confirmedAt: String?
}

struct VoiceSessionResponse: Codable {
    let session: VoiceSession
}

struct ApprovedDraftItemPayload: Codable {
    let type: TransactionType
    let amount: Double
    let currency: String
    let categoryId: String?
    let categoryName: String?
    let description: String
    let merchantName: String?
    let transactionDate: String
    let notes: String?
    let rememberMerchant: Bool
}

struct ConfirmVoiceSessionPayload: Codable {
    let items: [ApprovedDraftItemPayload]
}

struct ConfirmVoiceSessionResponse: Codable {
    let sessionId: String
    let savedTransactions: [Transaction]
    let learnedMemoriesCount: Int
}
