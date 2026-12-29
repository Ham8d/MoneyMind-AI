import Foundation

final class AnalyticsService {
    static let shared = AnalyticsService()
    private init() {}

    func fetchDashboard() async throws -> DashboardResponse {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.fetchDashboard() }
        }
        return try await APIClient.shared.request(path: APIEndpoints.dashboard)
    }

    func fetchAnalytics(months: Int = 6) async throws -> AnalyticsResponse {
        if APIConfig.isLocalMode {
            return try await MainActor.run { try LocalFinanceStore.shared.fetchAnalytics(months: months) }
        }
        return try await APIClient.shared.request(
            path: APIEndpoints.analyticsSummary,
            queryItems: [URLQueryItem(name: "months", value: "\(months)")]
        )
    }
}
