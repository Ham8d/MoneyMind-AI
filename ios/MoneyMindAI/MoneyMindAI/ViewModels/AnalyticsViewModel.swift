import Foundation
import Observation

@MainActor
@Observable
final class AnalyticsViewModel {
    var analytics: AnalyticsResponse?
    var selectedMonths: Int = 6
    var isLoading = false
    var errorMessage: String?

    let periodOptions: [(label: String, months: Int)] = [
        ("هذا الشهر", 1),
        ("3 أشهر", 3),
        ("6 أشهر", 6),
        ("سنة كاملة", 12)
    ]

    func load() async {
        isLoading = analytics == nil
        errorMessage = nil
        defer { isLoading = false }

        do {
            analytics = try await AnalyticsService.shared.fetchAnalytics(months: selectedMonths)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
