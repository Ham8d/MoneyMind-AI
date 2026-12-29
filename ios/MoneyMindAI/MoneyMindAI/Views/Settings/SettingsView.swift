import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = SettingsViewModel()

    @State private var showClearDataConfirm = false
    @State private var showDeleteAccountConfirm = false
    @State private var showLogoutConfirm = false

    private var biometric: BiometricKind {
        BiometricAuthManager.shared.availableBiometric
    }

    var body: some View {
        NavigationStack {
            List {
                // Account Profile Header
                if let user = appState.currentUser {
                    Section {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(MoneyMindTheme.aiGradient)
                                    .frame(width: 52, height: 52)
                                Text(String(user.fullName.prefix(1)))
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(.white)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(user.fullName)
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundStyle(MoneyMindTheme.textPrimary)
                                Text(user.email)
                                    .font(.system(size: 13))
                                    .foregroundStyle(MoneyMindTheme.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // Security (Face ID / Touch ID)
                Section("الأمان والخصوصية") {
                    Toggle(isOn: Binding(
                        get: { appState.settings.faceIdEnabled },
                        set: { newValue in
                            Task { await viewModel.toggleFaceID(newValue, appState: appState) }
                        }
                    )) {
                        Label(
                            biometric == .none ? "تفعيل Face ID / Touch ID" : "تفعيل \(biometric.titleAr)",
                            systemImage: biometric.iconName
                        )
                    }
                    .tint(MoneyMindTheme.accent)
                }

                // Currency & Language
                Section("العملة واللغة") {
                    Picker(selection: Binding(
                        get: { appState.settings.defaultCurrency },
                        set: { newCurrency in
                            Task { await viewModel.updateCurrency(newCurrency, appState: appState) }
                        }
                    )) {
                        ForEach(SupportedCurrency.allCases) { item in
                            Text(item.nameAr).tag(item.rawValue)
                        }
                    } label: {
                        Label("العملة الأساسية", systemImage: "banknote")
                    }

                    Picker(selection: Binding(
                        get: { appState.settings.dialect },
                        set: { newDialect in
                            Task { await viewModel.updateDialect(newDialect, appState: appState) }
                        }
                    )) {
                        Text("العربية (اللهجة العراقية + الفصحى)").tag("ar-IQ")
                        Text("العربية الفصحى").tag("ar-MSA")
                    } label: {
                        Label("اللغة واللهجة", systemImage: "globe")
                    }

                    Picker(selection: Binding(
                        get: { appState.settings.displayNumberFormat },
                        set: { newFormat in
                            Task { await viewModel.updateNumberFormat(newFormat, appState: appState) }
                        }
                    )) {
                        ForEach(NumberDisplayFormat.allCases) { fmt in
                            Text(fmt.titleAr).tag(fmt)
                        }
                    } label: {
                        Label("تنسيق الأرقام", systemImage: "textformat.123")
                    }
                }

                // AI Financial Memory & OpenAI Backend Connection
                Section("الذكاء الاصطناعي") {
                    NavigationLink {
                        AIBackendSettingsView()
                    } label: {
                        HStack {
                            Label("ربط الذكاء الاصطناعي (OpenAI)", systemImage: "sparkles")
                            Spacer()
                            Text(APIConfig.isLocalMode ? "محلي" : "سحابي")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                        }
                    }

                    NavigationLink {
                        FinancialMemoryView(viewModel: viewModel)
                    } label: {
                        Label("الذاكرة المالية الشخصية", systemImage: "brain.head.profile")
                    }
                }

                // Data Management & Account Deletion
                Section("إدارة البيانات والحساب") {
                    Button {
                        showClearDataConfirm = true
                    } label: {
                        Label("مسح جميع البيانات المالية", systemImage: "eraser.fill")
                            .foregroundStyle(MoneyMindTheme.warning)
                    }

                    Button(role: .destructive) {
                        showDeleteAccountConfirm = true
                    } label: {
                        Label("حذف الحساب والبيانات نهائياً", systemImage: "person.crop.circle.badge.xmark")
                            .foregroundStyle(MoneyMindTheme.expense)
                    }

                    Button {
                        showLogoutConfirm = true
                    } label: {
                        Label("تسجيل الخروج", systemImage: "rectangle.portrait.and.arrow.right")
                            .foregroundStyle(MoneyMindTheme.textPrimary)
                    }
                }

                // App Info & Developer
                Section("حول التطبيق والمطور") {
                    HStack {
                        Label("إصدار التطبيق", systemImage: "info.circle")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                    }

                    NavigationLink {
                        DeveloperView()
                    } label: {
                        Label("عن المطور – Developer", systemImage: "person.text.rectangle")
                    }
                }

                if let status = viewModel.statusMessage {
                    Section {
                        Text(status)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.income)
                    }
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.expense)
                    }
                }

                // Minimalist Apple-style Developer Signature Footer
                Section {
                    VStack(spacing: 4) {
                        Text("MoneyMind AI")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                        Text("Developed by Mohammed Bassem")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(MoneyMindTheme.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(MoneyMindTheme.background)
            .navigationTitle("الإعدادات")
            .confirmationDialog("مسح جميع العمليات والمحادثات والذاكرة المالية؟", isPresented: $showClearDataConfirm, titleVisibility: .visible) {
                Button("نعم، امسح البيانات المالية", role: .destructive) {
                    Task { await viewModel.clearFinancialData(appState: appState) }
                }
                Button("إلغاء", role: .cancel) {}
            }
            .confirmationDialog("هل أنت متأكد من حذف حسابك وجميع بياناتك نهائياً؟ لا يمكن التراجع عن هذا الإجراء.", isPresented: $showDeleteAccountConfirm, titleVisibility: .visible) {
                Button("حذف الحساب نهائياً", role: .destructive) {
                    Task { await viewModel.deleteAccount(appState: appState) }
                }
                Button("إلغاء", role: .cancel) {}
            }
            .confirmationDialog("تسجيل الخروج من MoneyMind AI؟", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                Button("تسجيل الخروج", role: .destructive) {
                    Task { await appState.signOut() }
                }
                Button("إلغاء", role: .cancel) {}
            }
        }
    }
}
