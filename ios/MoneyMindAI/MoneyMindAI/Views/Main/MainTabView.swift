import SwiftUI

/// Clean Apple-standard 5-tab navigation (avoids iOS 6-tab "More" controller crashes).
/// Settings is always 1 tap away from the Dashboard header.
struct MainTabView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var bindableState = appState

        TabView(selection: $bindableState.selectedTab) {
            DashboardView()
                .tabItem {
                    Label("الرئيسية", systemImage: "house.fill")
                }
                .tag(MainTab.dashboard)

            TransactionsView()
                .tabItem {
                    Label("العمليات", systemImage: "list.bullet.rectangle.portrait.fill")
                }
                .tag(MainTab.transactions)

            AIVoiceView()
                .tabItem {
                    Label("صوتي", systemImage: "mic.fill")
                }
                .tag(MainTab.voice)

            AnalyticsView()
                .tabItem {
                    Label("التحليلات", systemImage: "chart.pie.fill")
                }
                .tag(MainTab.analytics)

            AIAssistantView()
                .tabItem {
                    Label("المساعد", systemImage: "sparkles")
                }
                .tag(MainTab.assistant)
        }
        .tint(MoneyMindTheme.accent)
        .alert(
            "تنبيه: تجاوزت حد المصروفات ⚠️",
            isPresented: Binding(
                get: { appState.budgetWarningMessage != nil },
                set: { if !$0 { appState.budgetWarningMessage = nil } }
            )
        ) {
            Button("حسناً، فهمت", role: .cancel) {
                appState.budgetWarningMessage = nil
            }
        } message: {
            Text(appState.budgetWarningMessage ?? "")
        }
    }
}
