import Foundation

final class AnalyticsService {
    static let shared = AnalyticsService()
    private init() {}

    func fetchDashboard() async throws -> DashboardResponse {
        try await APIClient.shared.request(path: APIEndpoints.dashboard)
    }

    func fetchAnalytics(months: Int = 6) async throws -> AnalyticsResponse {
        try await APIClient.shared.request(
            path: APIEndpoints.analyticsSummary,
            queryItems: [URLQueryItem(name: "months", value: "\(months)")]
        )
    }
}
