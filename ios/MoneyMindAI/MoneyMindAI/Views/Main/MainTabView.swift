import SwiftUI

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
                    Label("صوتي AI", systemImage: "mic.fill")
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

            SettingsView()
                .tabItem {
                    Label("الإعدادات", systemImage: "gearshape.fill")
                }
                .tag(MainTab.settings)
        }
        .tint(MoneyMindTheme.accent)
    }
}
