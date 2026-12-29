import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = SettingsViewModel()

    @State private var showClearDataAlert = false
    @State private var showEditNameSheet = false
    @State private var editedName = ""
    @State private var showBudgetSheet = false
    @State private var showDeveloperSheet = false
    @State private var weeklyBudgetInput = ""
    @State private var budgetInput = ""
    @State private var weeklyBudget = AppPreferences.weeklyBudgetLimit
    @State private var monthlyBudget = AppPreferences.monthlyBudgetLimit
    @State private var budgetStatus = LocalFinanceStore.shared.fetchBudgetStatus()
    @State private var hapticsEnabled = AppPreferences.hapticsEnabled
    @State private var stats = LocalFinanceStore.shared.fetchAccountStats()

    private var biometric: BiometricKind {
        BiometricAuthManager.shared.availableBiometric
    }

    private var csvExportText: String {
        LocalFinanceStore.shared.exportTransactionsCSV()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // 1. iOS 27 Liquid Glass Profile & Brand Card
                    profileHeroCard

                    // 2. Voice Engine & Financial Memory Section
                    settingsSection(title: "الصوت والذاكرة المالية", icon: "waveform") {
                        HStack(spacing: 12) {
                            settingsIcon("waveform.circle.fill", tint: MoneyMindTheme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("محرك الصوت والفهم العراقي")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("Apple Speech محلي ومجاني بدون مفاتيح خارجية")
                                    .font(.system(size: 12))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                            Spacer()
                            Text("نشط")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(MoneyMindTheme.income)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(MoneyMindTheme.incomeSoft)
                                .clipShape(Capsule())
                        }

                        Divider().overlay(MoneyMindTheme.hairline)

                        NavigationLink {
                            FinancialMemoryView(viewModel: viewModel)
                        } label: {
                            HStack(spacing: 12) {
                                settingsIcon("brain.head.profile", tint: Color(hex: "#6366F1"))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("الذاكرة المالية الشخصية")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text("\(stats.memoriesCount) قاعدة محفوظة لفهم متاجرك وتفضيلاتك")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    // 3. Budget & Categories
                    settingsSection(title: "حدود المصروفات والتصنيفات", icon: "chart.bar.doc.horizontal") {
                        if let warning = budgetStatus.warningMessage(numberFormat: appState.settings.displayNumberFormat) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.expense)
                                    .padding(.top, 2)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("تحذير: تجاوزت الحد المحدد!")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(MoneyMindTheme.expense)
                                    Text(warning)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(11)
                            .background(MoneyMindTheme.expenseSoft.opacity(0.9))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(MoneyMindTheme.expense.opacity(0.3), lineWidth: 1)
                            )
                        }

                        Button {
                            weeklyBudgetInput = weeklyBudget > 0 ? String(format: "%.0f", weeklyBudget) : ""
                            budgetInput = monthlyBudget > 0 ? String(format: "%.0f", monthlyBudget) : ""
                            AppPreferences.triggerImpact(.light)
                            showBudgetSheet = true
                        } label: {
                            HStack(spacing: 12) {
                                settingsIcon("calendar.badge.clock", tint: budgetStatus.isWeeklyExceeded ? MoneyMindTheme.expense : MoneyMindTheme.warning)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("الحد الأسبوعي للمصروفات")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text(
                                        weeklyBudget > 0
                                        ? CurrencyFormatter.format(weeklyBudget, currency: appState.settings.defaultCurrency, numberFormat: appState.settings.displayNumberFormat)
                                        : "غير محدد — اضغط لضبط الحد الأسبوعي"
                                    )
                                    .font(.system(size: 12))
                                    .foregroundStyle(budgetStatus.isWeeklyExceeded ? MoneyMindTheme.expense : (weeklyBudget > 0 ? MoneyMindTheme.accent : MoneyMindTheme.textSecondary))
                                }
                                Spacer()
                                if budgetStatus.isWeeklyExceeded {
                                    Text("تم التجاوز")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(MoneyMindTheme.expense)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(MoneyMindTheme.expenseSoft)
                                        .clipShape(Capsule())
                                }
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(MoneyMindTheme.hairline)

                        Button {
                            weeklyBudgetInput = weeklyBudget > 0 ? String(format: "%.0f", weeklyBudget) : ""
                            budgetInput = monthlyBudget > 0 ? String(format: "%.0f", monthlyBudget) : ""
                            AppPreferences.triggerImpact(.light)
                            showBudgetSheet = true
                        } label: {
                            HStack(spacing: 12) {
                                settingsIcon("target", tint: budgetStatus.isMonthlyExceeded ? MoneyMindTheme.expense : MoneyMindTheme.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("الحد الشهري للمصروفات")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text(
                                        monthlyBudget > 0
                                        ? CurrencyFormatter.format(monthlyBudget, currency: appState.settings.defaultCurrency, numberFormat: appState.settings.displayNumberFormat)
                                        : "غير محدد — اضغط لضبط الحد الشهري"
                                    )
                                    .font(.system(size: 12))
                                    .foregroundStyle(budgetStatus.isMonthlyExceeded ? MoneyMindTheme.expense : (monthlyBudget > 0 ? MoneyMindTheme.accent : MoneyMindTheme.textSecondary))
                                }
                                Spacer()
                                if budgetStatus.isMonthlyExceeded {
                                    Text("تم التجاوز")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(MoneyMindTheme.expense)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(MoneyMindTheme.expenseSoft)
                                        .clipShape(Capsule())
                                }
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(MoneyMindTheme.hairline)

                        NavigationLink {
                            CategoriesManagerView()
                        } label: {
                            HStack(spacing: 12) {
                                settingsIcon("square.grid.2x2.fill", tint: Color(hex: "#0EA5E9"))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("إدارة التصنيفات")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text("\(stats.categoriesCount) تصنيفاً متاحاً — أضف تصنيفاتك الخاصة")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    // 4. Currency, Language & Experience
                    settingsSection(title: "العملة واللغة وتجربة الاستخدام", icon: "globe") {
                        HStack(spacing: 12) {
                            settingsIcon("banknote.fill", tint: MoneyMindTheme.income)
                            Text("العملة الأساسية")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)
                            Spacer()
                            Picker("العملة", selection: Binding(
                                get: { appState.settings.defaultCurrency },
                                set: { newCurrency in
                                    Task { await viewModel.updateCurrency(newCurrency, appState: appState) }
                                }
                            )) {
                                ForEach(SupportedCurrency.allCases) { item in
                                    Text(item.rawValue).tag(item.rawValue)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        Divider().overlay(MoneyMindTheme.hairline)

                        HStack(spacing: 12) {
                            settingsIcon("waveform.and.mic", tint: MoneyMindTheme.accent)
                            Text("اللغة واللهجة")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)
                            Spacer()
                            Picker("اللهجة", selection: Binding(
                                get: { appState.settings.dialect },
                                set: { newDialect in
                                    Task { await viewModel.updateDialect(newDialect, appState: appState) }
                                }
                            )) {
                                Text("عراقية + فصحى").tag("ar-IQ")
                                Text("العربية الفصحى").tag("ar-MSA")
                            }
                            .pickerStyle(.menu)
                        }

                        Divider().overlay(MoneyMindTheme.hairline)

                        HStack(spacing: 12) {
                            settingsIcon("textformat.123", tint: Color(hex: "#8B5CF6"))
                            Text("تنسيق الأرقام")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)
                            Spacer()
                            Picker("الأرقام", selection: Binding(
                                get: { appState.settings.displayNumberFormat },
                                set: { newFormat in
                                    Task { await viewModel.updateNumberFormat(newFormat, appState: appState) }
                                }
                            )) {
                                ForEach(NumberDisplayFormat.allCases) { fmt in
                                    Text(fmt.titleAr).tag(fmt)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        Divider().overlay(MoneyMindTheme.hairline)

                        Toggle(isOn: $hapticsEnabled) {
                            HStack(spacing: 12) {
                                settingsIcon("hand.tap.fill", tint: Color(hex: "#EC4899"))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("الاهتزاز اللمسي (Haptics)")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text("استجابة لمسية ناعمة عند التسجيل والحفظ")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                            }
                        }
                        .tint(MoneyMindTheme.accent)
                        .onChange(of: hapticsEnabled) { _, newValue in
                            AppPreferences.hapticsEnabled = newValue
                            if newValue { AppPreferences.triggerImpact(.medium) }
                        }
                    }

                    // 5. Security & Privacy
                    settingsSection(title: "الأمان والخصوصية", icon: "lock.shield.fill") {
                        Toggle(isOn: Binding(
                            get: { appState.settings.faceIdEnabled },
                            set: { newValue in
                                Task { await viewModel.toggleFaceID(newValue, appState: appState) }
                            }
                        )) {
                            HStack(spacing: 12) {
                                settingsIcon(biometric.iconName, tint: MoneyMindTheme.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(biometric == .none ? "قفل Face ID / Touch ID" : "تفعيل \(biometric.titleAr)")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text("حماية فورية لبياناتك عند فتح التطبيق")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                            }
                        }
                        .tint(MoneyMindTheme.accent)

                        Divider().overlay(MoneyMindTheme.hairline)

                        HStack(spacing: 12) {
                            settingsIcon("key.icloud.fill", tint: MoneyMindTheme.income)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("حماية Apple Keychain")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text("المفاتيح والبيانات محمية ومشفرة على جهازك فقط")
                                    .font(.system(size: 12))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundStyle(MoneyMindTheme.income)
                        }
                    }

                    // 6. Data & Reports
                    settingsSection(title: "إدارة البيانات والتقارير", icon: "externaldrive.fill") {
                        ShareLink(
                            item: csvExportText,
                            subject: Text("تقرير MoneyMind AI المالي"),
                            message: Text("تقرير العمليات المالية من تطبيق MoneyMind AI")
                        ) {
                            HStack(spacing: 12) {
                                settingsIcon("square.and.arrow.up.fill", tint: MoneyMindTheme.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("تصدير العمليات (ملف CSV)")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text("مشاركة أو حفظ جميع عملياتك كجدول بيانات")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(MoneyMindTheme.hairline)

                        Button(role: .destructive) {
                            showClearDataAlert = true
                        } label: {
                            HStack(spacing: 12) {
                                settingsIcon("trash.fill", tint: MoneyMindTheme.expense)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("مسح جميع البيانات المالية")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.expense)
                                    Text("حذف العمليات والمحادثات والذاكرة والبدء من جديد")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    // 7. About App & Developer
                    settingsSection(title: "حول التطبيق والمطور", icon: "info.circle.fill") {
                        HStack(spacing: 12) {
                            settingsIcon("sparkles.rectangle.stack.fill", tint: MoneyMindTheme.accent)
                            Text("لغة التصميم")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)
                            Spacer()
                            Text("iOS 27 Liquid Glass")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .liquidGlassPill()
                        }

                        Divider().overlay(MoneyMindTheme.hairline)

                        HStack(spacing: 12) {
                            settingsIcon("app.badge.checkmark.fill", tint: MoneyMindTheme.textSecondary)
                            Text("إصدار التطبيق")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textPrimary)
                            Spacer()
                            Text("2.1.0")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                        }

                        Divider().overlay(MoneyMindTheme.hairline)

                        Button {
                            AppPreferences.triggerImpact(.medium)
                            showDeveloperSheet = true
                        } label: {
                            HStack(spacing: 12) {
                                settingsIcon("person.text.rectangle.fill", tint: MoneyMindTheme.accentDeep)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("عن المطور – Developer")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Text("محمد باسم • Telegram & WhatsApp")
                                        .font(.system(size: 12))
                                        .foregroundStyle(MoneyMindTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.up")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(MoneyMindTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    if let status = viewModel.statusMessage {
                        Text(status)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.income)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(MoneyMindTheme.incomeSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.expense)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(MoneyMindTheme.expenseSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Developer Brand Signature Footer
                    VStack(spacing: 8) {
                        BrandLogoView(size: 38)
                        Text("MoneyMind AI")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                        Text("Developed by Mohammed Bassem")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .background(LiquidGlassBackground())
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("إغلاق") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                stats = LocalFinanceStore.shared.fetchAccountStats()
                weeklyBudget = AppPreferences.weeklyBudgetLimit
                monthlyBudget = AppPreferences.monthlyBudgetLimit
                budgetStatus = LocalFinanceStore.shared.fetchBudgetStatus()
                hapticsEnabled = AppPreferences.hapticsEnabled
            }
            .onChange(of: appState.dataRefreshTrigger) { _, _ in
                stats = LocalFinanceStore.shared.fetchAccountStats()
                budgetStatus = LocalFinanceStore.shared.fetchBudgetStatus()
            }
            .alert("مسح جميع البيانات المالية؟", isPresented: $showClearDataAlert) {
                Button("نعم، امسح الكل", role: .destructive) {
                    Task {
                        await viewModel.clearFinancialData(appState: appState)
                        stats = LocalFinanceStore.shared.fetchAccountStats()
                        budgetStatus = LocalFinanceStore.shared.fetchBudgetStatus()
                    }
                }
                Button("إلغاء", role: .cancel) {}
            } message: {
                Text("سيتم حذف جميع العمليات والمحادثات والذاكرة المالية المحفوظة على الجهاز والبدء من جديد.")
            }
            .sheet(isPresented: $showDeveloperSheet) {
                DeveloperView()
                    .presentationDetents([.fraction(0.76), .large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(34)
                    .presentationBackground(.ultraThinMaterial)
            }
            .sheet(isPresented: $showEditNameSheet) {
                NavigationStack {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("الاسم الظاهر في التطبيق")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                        TextField("أدخل اسمك", text: $editedName)
                            .padding(14)
                            .background(MoneyMindTheme.secondarySurface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Spacer()
                    }
                    .padding(20)
                    .background(LiquidGlassBackground())
                    .navigationTitle("تعديل الاسم")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("إلغاء") { showEditNameSheet = false }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("حفظ") {
                                if let updated = try? LocalFinanceStore.shared.updateUserProfileName(editedName) {
                                    appState.currentUser = updated
                                    AppPreferences.triggerSuccess()
                                }
                                showEditNameSheet = false
                            }
                            .fontWeight(.bold)
                            .disabled(editedName.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                        }
                    }
                }
                .presentationDetents([.fraction(0.32)])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(32)
            }
            .sheet(isPresented: $showBudgetSheet) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            Text("حدد حدّك الأسبوعي و/أو الشهري (\(appState.settings.defaultCurrency))، وسيقوم MoneyMind AI بتنبيهك فوراً عند تجاوز المبلغ المحدد.")
                                .font(.system(size: 13.5))
                                .foregroundStyle(MoneyMindTheme.textSecondary)

                            // Weekly Limit Card
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Label("الحد الأسبوعي (آخر 7 أيام)", systemImage: "calendar.badge.clock")
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Spacer()
                                    if !weeklyBudgetInput.isEmpty {
                                        Button("مسح") { weeklyBudgetInput = "" }
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(MoneyMindTheme.expense)
                                    }
                                }

                                TextField("مثال: 150000", text: $weeklyBudgetInput)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .padding(13)
                                    .background(MoneyMindTheme.secondarySurface.opacity(0.85))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                if appState.settings.defaultCurrency == "IQD" {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 8) {
                                            ForEach([50000, 100000, 150000, 250000, 500000], id: \.self) { preset in
                                                Button("\(preset / 1000) ألف") {
                                                    AppPreferences.triggerImpact(.light)
                                                    weeklyBudgetInput = "\(preset)"
                                                }
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(MoneyMindTheme.accent)
                                                .padding(.horizontal, 11)
                                                .padding(.vertical, 6)
                                                .liquidGlassPill()
                                            }
                                        }
                                    }
                                }
                            }
                            .liquidGlassCard(cornerRadius: 22, padding: 15)

                            // Monthly Limit Card
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Label("الحد الشهري للمصروفات", systemImage: "target")
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundStyle(MoneyMindTheme.textPrimary)
                                    Spacer()
                                    if !budgetInput.isEmpty {
                                        Button("مسح") { budgetInput = "" }
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(MoneyMindTheme.expense)
                                    }
                                }

                                TextField("مثال: 500000", text: $budgetInput)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                    .padding(13)
                                    .background(MoneyMindTheme.secondarySurface.opacity(0.85))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                if appState.settings.defaultCurrency == "IQD" {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 8) {
                                            ForEach([250000, 500000, 1000000, 1500000, 2000000], id: \.self) { preset in
                                                Button("\(preset / 1000) ألف") {
                                                    AppPreferences.triggerImpact(.light)
                                                    budgetInput = "\(preset)"
                                                }
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(MoneyMindTheme.accent)
                                                .padding(.horizontal, 11)
                                                .padding(.vertical, 6)
                                                .liquidGlassPill()
                                            }
                                        }
                                    }
                                }
                            }
                            .liquidGlassCard(cornerRadius: 22, padding: 15)
                        }
                        .padding(20)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .background(LiquidGlassBackground())
                    .navigationTitle("حدود المصروفات")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("إلغاء") { showBudgetSheet = false }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("حفظ") {
                                let wVal = ArabicNumberConverter.parseDouble(from: weeklyBudgetInput) ?? 0
                                let mVal = ArabicNumberConverter.parseDouble(from: budgetInput) ?? 0
                                AppPreferences.weeklyBudgetLimit = max(0, wVal)
                                AppPreferences.monthlyBudgetLimit = max(0, mVal)
                                weeklyBudget = AppPreferences.weeklyBudgetLimit
                                monthlyBudget = AppPreferences.monthlyBudgetLimit
                                budgetStatus = LocalFinanceStore.shared.fetchBudgetStatus()
                                AppPreferences.triggerSuccess()
                                appState.notifyDataChanged()
                                showBudgetSheet = false
                                if budgetStatus.isAnyExceeded {
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                        appState.checkBudgetLimitWarning()
                                    }
                                }
                            }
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
                .presentationDetents([.fraction(0.75), .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(34)
                .presentationBackground(.ultraThinMaterial)
            }
        }
    }

    private var profileHeroCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                BrandLogoView(size: 62, showGlow: true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.currentUser?.fullName ?? "مستخدم MoneyMind")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.textPrimary)

                    Text("MoneyMind AI • حفظ محلي آمن")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(MoneyMindTheme.textSecondary)
                }

                Spacer()

                Button {
                    editedName = appState.currentUser?.fullName ?? ""
                    showEditNameSheet = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(MoneyMindTheme.accent)
                        .frame(width: 36, height: 36)
                        .liquidGlassPill()
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                statMiniPill(title: "العمليات", value: "\(stats.transactionsCount)")
                statMiniPill(title: "التصنيفات", value: "\(stats.categoriesCount)")
                statMiniPill(title: "الذاكرة", value: "\(stats.memoriesCount)")
            }
        }
        .liquidGlassCard(cornerRadius: 26, padding: 18)
    }

    private func statMiniPill(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(MoneyMindTheme.accent)
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(MoneyMindTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(MoneyMindTheme.hairline, lineWidth: 1)
        )
    }

    private func settingsSection<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.accent)
                Text(title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(MoneyMindTheme.textSecondary)
            }
            .padding(.horizontal, 6)

            VStack(spacing: 12) {
                content()
            }
            .liquidGlassCard(cornerRadius: 22, padding: 15)
        }
    }

    private func settingsIcon(_ systemName: String, tint: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tint.opacity(0.14))
                .frame(width: 34, height: 34)
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
        }
    }
}
