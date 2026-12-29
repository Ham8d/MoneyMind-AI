import Combine
import SwiftUI
import UIKit

/// iOS 27 Floating Liquid Glass Tab Bar navigation.
/// Uses a VStack layout so every tab's content (including the Assistant composer bar
/// and Dashboard's bottom transaction rows) sits strictly ABOVE the floating dock
/// and never gets covered, while automatically hiding the dock when the keyboard opens.
struct MainTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var tabGlassNamespace
    @State private var isKeyboardVisible = false

    private let tabs: [(tab: MainTab, title: String, icon: String)] = [
        (.dashboard, "الرئيسية", "house.fill"),
        (.transactions, "العمليات", "list.bullet.rectangle.portrait.fill"),
        (.voice, "صوتي", "mic.fill"),
        (.analytics, "التحليلات", "chart.pie.fill"),
        (.assistant, "المساعد", "sparkles")
    ]

    var body: some View {
        ZStack {
            LiquidGlassBackground()

            VStack(spacing: 0) {
                Group {
                    switch appState.selectedTab {
                    case .dashboard:
                        DashboardView()
                    case .transactions:
                        TransactionsView()
                    case .voice:
                        AIVoiceView()
                    case .analytics:
                        AnalyticsView()
                    case .assistant:
                        AIAssistantView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if !isKeyboardVisible {
                    floatingLiquidGlassTabBar
                        .padding(.horizontal, 14)
                        .padding(.top, 8)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) {
                isKeyboardVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) {
                isKeyboardVisible = false
            }
        }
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

    private var floatingLiquidGlassTabBar: some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 4) {
            ForEach(tabs, id: \.tab) { item in
                let isSelected = appState.selectedTab == item.tab
                Button {
                    if appState.selectedTab != item.tab {
                        AppPreferences.triggerImpact(.light)
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                            appState.selectedTab = item.tab
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: item.tab == .voice ? 18.5 : 17, weight: isSelected ? .bold : .semibold))
                            .symbolEffect(.bounce, value: isSelected)

                        Text(item.title)
                            .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? MoneyMindTheme.accent : MoneyMindTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: isDark
                                            ? [Color(hex: "#1E3A8A").opacity(0.65), Color(hex: "#172554").opacity(0.55)]
                                            : [Color.white.opacity(0.92), Color(hex: "#EAF2FF").opacity(0.82)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(isDark ? Color(hex: "#60A5FA").opacity(0.45) : Color.white.opacity(0.95), lineWidth: 1.2)
                                )
                                .shadow(color: MoneyMindTheme.accent.opacity(isDark ? 0.30 : 0.16), radius: 8, y: 3)
                                .matchedGeometryEffect(id: "activeGlassTabLens", in: tabGlassNamespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .background(
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color.white.opacity(0.10), Color(hex: "#0F172A").opacity(0.55)]
                            : [Color.white.opacity(0.62), Color.white.opacity(0.36)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        )
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(MoneyMindTheme.glassRimGradient(for: colorScheme), lineWidth: 1.4)
        )
        .shadow(color: isDark ? Color.black.opacity(0.5) : MoneyMindTheme.accentDeep.opacity(0.13), radius: 22, x: 0, y: 10)
        .shadow(color: isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.75), radius: 1, x: 0, y: -1)
    }
}
