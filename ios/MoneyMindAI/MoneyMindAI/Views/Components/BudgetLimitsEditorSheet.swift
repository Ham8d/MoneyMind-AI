import SwiftUI

/// Reusable swipeable iOS 27 Liquid Glass bottom sheet for configuring
/// Weekly & Monthly spending limits from both Dashboard and Settings.
struct BudgetLimitsEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var onSaved: (() -> Void)? = nil

    @State private var weeklyBudgetInput = ""
    @State private var monthlyBudgetInput = ""

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.white.opacity(0.42),
                    Color(hex: "#E6F0FF").opacity(0.32),
                    Color.white.opacity(0.48)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#1A56DB").opacity(0.16), Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 170
                    )
                )
                .frame(width: 320, height: 320)
                .offset(x: 110, y: -160)
                .allowsHitTesting(false)

            NavigationStack {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 10) {
                            BrandLogoView(size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ضبط حدود المصروفات")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("سيتم تنبيهك وتحذيرك فوراً عند تجاوز المبلغ المحدد")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlassCard(cornerRadius: 20, padding: 14)

                        // Weekly Limit Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("الحد الأسبوعي (آخر 7 أيام)", systemImage: "calendar.badge.clock")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Spacer()
                                if !weeklyBudgetInput.isEmpty {
                                    Button("مسح") {
                                        AppPreferences.triggerImpact(.light)
                                        weeklyBudgetInput = ""
                                    }
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.expense)
                                }
                            }

                            TextField("مثال: 150000", text: $weeklyBudgetInput)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                                .padding(13)
                                .background(Color.white.opacity(0.62))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1)
                                )

                            if appState.settings.defaultCurrency == "IQD" {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach([50000, 100000, 150000, 250000, 500000], id: \.self) { preset in
                                            Button {
                                                AppPreferences.triggerImpact(.light)
                                                weeklyBudgetInput = "\(preset)"
                                            } label: {
                                                Text("\(preset / 1000) ألف")
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(MoneyMindTheme.accent)
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 7)
                                                    .liquidGlassPill()
                                                    .contentShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                        .liquidGlassCard(cornerRadius: 24, padding: 16)

                        // Monthly Limit Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("الحد الشهري للمصروفات", systemImage: "target")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Spacer()
                                if !monthlyBudgetInput.isEmpty {
                                    Button("مسح") {
                                        AppPreferences.triggerImpact(.light)
                                        monthlyBudgetInput = ""
                                    }
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.expense)
                                }
                            }

                            TextField("مثال: 500000", text: $monthlyBudgetInput)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                                .padding(13)
                                .background(Color.white.opacity(0.62))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(MoneyMindTheme.glassRimGradient, lineWidth: 1)
                                )

                            if appState.settings.defaultCurrency == "IQD" {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach([250000, 500000, 1000000, 1500000, 2000000], id: \.self) { preset in
                                            Button {
                                                AppPreferences.triggerImpact(.light)
                                                monthlyBudgetInput = "\(preset)"
                                            } label: {
                                                Text("\(preset / 1000) ألف")
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(MoneyMindTheme.accent)
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 7)
                                                    .liquidGlassPill()
                                                    .contentShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                        .liquidGlassCard(cornerRadius: 24, padding: 16)

                        Button {
                            saveLimits()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                Text("حفظ حدود المصروفات")
                                    .font(.system(size: 15.5, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(MoneyMindTheme.aiGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color.white.opacity(0.42), lineWidth: 1.2)
                            )
                            .shadow(color: MoneyMindTheme.accent.opacity(0.26), radius: 14, y: 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
                .background(Color.clear)
                .navigationTitle("الحد الأسبوعي والشهري")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("إلغاء") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("حفظ") { saveLimits() }
                            .fontWeight(.bold)
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("تم") {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                        .fontWeight(.bold)
                    }
                }
            }
            .onAppear {
                let w = AppPreferences.weeklyBudgetLimit
                let m = AppPreferences.monthlyBudgetLimit
                weeklyBudgetInput = w > 0 ? String(format: "%.0f", w) : ""
                monthlyBudgetInput = m > 0 ? String(format: "%.0f", m) : ""
            }
        }
    }

    private func saveLimits() {
        let wVal = ArabicNumberConverter.parseDouble(from: weeklyBudgetInput) ?? 0
        let mVal = ArabicNumberConverter.parseDouble(from: monthlyBudgetInput) ?? 0
        AppPreferences.weeklyBudgetLimit = max(0, wVal)
        AppPreferences.monthlyBudgetLimit = max(0, mVal)
        AppPreferences.triggerSuccess()
        appState.notifyDataChanged()
        onSaved?()
        dismiss()

        let status = LocalFinanceStore.shared.fetchBudgetStatus()
        if status.isAnyExceeded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                appState.checkBudgetLimitWarning()
            }
        }
    }
}
