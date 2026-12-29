import Foundation

struct SuccessResponse: Codable {
    let success: Bool
    let message: String?
}

/// Thread-safe async/await HTTP client with Keychain JWT injection,
/// automatic refresh token rotation on 401, and multipart audio uploads.
actor APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private var isRefreshing = false

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 45
        config.timeoutIntervalForResource = 120
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
    }

    func request<T: Decodable>(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem]? = nil,
        body: Encodable? = nil,
        requiresAuth: Bool = true
    ) async throws -> T {
        try await executeRequest(
            path: path,
            method: method,
            queryItems: queryItems,
            bodyData: body.flatMap { try? encoder.encode(AnyEncodable($0)) },
            contentType: body != nil ? "application/json" : nil,
            requiresAuth: requiresAuth,
            allowRetryAfterRefresh: true
        )
    }

    func uploadAudio<T: Decodable>(
        path: String,
        audioFileURL: URL,
        durationSeconds: Double
    ) async throws -> T {
        let boundary = "MoneyMind-\(UUID().uuidString)"
        let audioData = try Data(contentsOf: audioFileURL)
        var body = Data()

        // durationSeconds field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"durationSeconds\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(String(format: "%.2f", durationSeconds))\r\n".data(using: .utf8)!)

        // audio file part
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"audio\"; filename=\"\(audioFileURL.lastPathComponent)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/mp4\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        return try await executeRequest(
            path: path,
            method: "POST",
            queryItems: nil,
            bodyData: body,
            contentType: "multipart/form-data; boundary=\(boundary)",
            requiresAuth: true,
            allowRetryAfterRefresh: true
        )
    }

    private func executeRequest<T: Decodable>(
        path: String,
        method: String,
        queryItems: [URLQueryItem]?,
        bodyData: Data?,
        contentType: String?,
        requiresAuth: Bool,
        allowRetryAfterRefresh: Bool
    ) async throws -> T {
        guard var components = URLComponents(url: APIConfig.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        if let queryItems, !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let contentType {
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if let bodyData {
            req.httpBody = bodyData
        }
        if requiresAuth, let accessToken = KeychainManager.shared.getAccessToken() {
            req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.networkFailure(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkFailure("استجابة غير صالحة")
        }

        if http.statusCode == 401 && requiresAuth && allowRetryAfterRefresh {
            if await attemptTokenRefresh() {
                return try await executeRequest(
                    path: path,
                    method: method,
                    queryItems: queryItems,
                    bodyData: bodyData,
                    contentType: contentType,
                    requiresAuth: requiresAuth,
                    allowRetryAfterRefresh: false
                )
            }
            throw APIError.unauthorized("انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً")
        }

        guard (200...299).contains(http.statusCode) else {
            if let envelope = try? decoder.decode(APIErrorEnvelope.self, from: data) {
                if http.statusCode == 401 {
                    throw APIError.unauthorized(envelope.error.message)
                }
                throw APIError.serverError(
                    statusCode: http.statusCode,
                    code: envelope.error.code,
                    message: envelope.error.message
                )
            }
            throw APIError.serverError(
                statusCode: http.statusCode,
                code: "HTTP_\(http.statusCode)",
                message: "حدث خطأ من الخادم (رمز \(http.statusCode))"
            )
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decodingFailure(error.localizedDescription)
        }
    }

    private func attemptTokenRefresh() async -> Bool {
        guard !isRefreshing, let refreshToken = KeychainManager.shared.getRefreshToken() else {
            return false
        }
        isRefreshing = true
        defer { isRefreshing = false }

        struct RefreshBody: Encodable {
            let refreshToken: String
            let deviceName: String
        }

        do {
            let bodyData = try encoder.encode(RefreshBody(refreshToken: refreshToken, deviceName: "iPhone"))
            let response: RefreshTokenResponse = try await executeRequest(
                path: APIEndpoints.refresh,
                method: "POST",
                queryItems: nil,
                bodyData: bodyData,
                contentType: "application/json",
                requiresAuth: false,
                allowRetryAfterRefresh: false
            )
            KeychainManager.shared.saveTokens(
                accessToken: response.accessToken,
                refreshToken: response.refreshToken
            )
            return true
        } catch {
            KeychainManager.shared.clearTokens()
            return false
        }
    }
}

private struct AnyEncodable: Encodable {
    private let encodeImpl: (Encoder) throws -> Void

    init(_ wrapped: Encodable) {
        self.encodeImpl = wrapped.encode(to:)
    }

    func encode(to encoder: Encoder) throws {
        try encodeImpl(encoder)
    }
}
