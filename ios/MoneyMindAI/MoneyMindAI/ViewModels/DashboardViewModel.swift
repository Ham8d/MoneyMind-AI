import Foundation
import Observation

@MainActor
@Observable
final class DashboardViewModel {
    var dashboard: DashboardResponse?
    var isLoading = false
    var errorMessage: String?

    func load() async {
        isLoading = dashboard == nil
        errorMessage = nil
        defer { isLoading = false }

        do {
            dashboard = try await AnalyticsService.shared.fetchDashboard()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
