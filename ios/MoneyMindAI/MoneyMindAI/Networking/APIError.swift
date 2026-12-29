import Foundation

struct APIErrorEnvelope: Codable {
    struct Body: Codable {
        let code: String
        let message: String
    }
    let error: Body
}

enum APIError: LocalizedError {
    case invalidURL
    case unauthorized(String)
    case serverError(statusCode: Int, code: String, message: String)
    case networkFailure(String)
    case decodingFailure(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "رابط الخادم غير صالح"
        case .unauthorized(let message):
            return message
        case .serverError(_, _, let message):
            return message
        case .networkFailure(let message):
            return "تعذر الاتصال بالخادم: \(message)"
        case .decodingFailure:
            return "حدث خطأ أثناء قراءة البيانات من الخادم"
        }
    }
}
