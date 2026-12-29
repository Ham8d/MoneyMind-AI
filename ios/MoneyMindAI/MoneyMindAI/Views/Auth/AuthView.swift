import SwiftUI

struct AuthView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = AuthViewModel()

    var body: some View {
        @Bindable var viewModel = self.viewModel
        ScrollView {
            VStack(spacing: 28) {
                // Brand Hero
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(MoneyMindTheme.aiGradient)
                            .frame(width: 78, height: 78)
                            .shadow(color: MoneyMindTheme.accent.opacity(0.28), radius: 18, y: 10)

                        Image(systemName: "waveform.and.magnifyingglass")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    VStack(spacing: 6) {
                        Text("MoneyMind AI")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(MoneyMindTheme.textPrimary)

                        Text("مساعدك المالي الشخصي بالصوت والذكاء الاصطناعي")
                            .font(.system(size: 15))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 36)

                // Mode Switcher
                Picker("الوضع", selection: $viewModel.isRegisterMode) {
                    Text("تسجيل الدخول").tag(false)
                    Text("إنشاء حساب").tag(true)
                }
                .pickerStyle(.segmented)

                // Form Card
                VStack(spacing: 16) {
                    if viewModel.isRegisterMode {
                        inputField(
                            title: "الاسم الكامل",
                            placeholder: "مثال: علي حسين",
                            icon: "person.fill",
                            text: $viewModel.fullName
                        )
                    }

                    inputField(
                        title: "البريد الإلكتروني",
                        placeholder: "name@example.com",
                        icon: "envelope.fill",
                        text: $viewModel.email,
                        keyboardType: .emailAddress
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        Text("كلمة المرور")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MoneyMindTheme.textSecondary)

                        HStack(spacing: 10) {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(MoneyMindTheme.textTertiary)
                            SecureField("••••••••", text: $viewModel.password)
                                .textContentType(viewModel.isRegisterMode ? .newPassword : .password)
                        }
                        .padding(14)
                        .background(MoneyMindTheme.secondarySurface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if viewModel.isRegisterMode {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("العملة الافتراضية")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(MoneyMindTheme.textSecondary)

                            Picker("العملة", selection: $viewModel.selectedCurrency) {
                                ForEach(SupportedCurrency.allCases) { currency in
                                    Text(currency.nameAr).tag(currency.rawValue)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(MoneyMindTheme.secondarySurface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    if let error = viewModel.errorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(MoneyMindTheme.expense)
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(MoneyMindTheme.expense)
                            Spacer()
                        }
                        .padding(12)
                        .background(MoneyMindTheme.expenseSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button {
                        Task { await viewModel.submit(appState: appState) }
                    } label: {
                        HStack {
                            if viewModel.isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text(viewModel.isRegisterMode ? "إنشاء الحساب" : "تسجيل الدخول")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(MoneyMindTheme.aiGradient)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .disabled(viewModel.isLoading)
                    .padding(.top, 4)
                }
                .appleCard()

                // Connection Mode (Local instant mode on iPhone vs Remote Backend API)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: viewModel.connectionMode == .local ? "iphone" : "server.rack")
                            .foregroundStyle(MoneyMindTheme.accent)
                        Text("وضع التشغيل")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(MoneyMindTheme.textPrimary)
                        Spacer()
                        Text(viewModel.connectionMode == .local ? "جاهز فوراً" : "سحابي")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(viewModel.connectionMode == .local ? MoneyMindTheme.income : MoneyMindTheme.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(viewModel.connectionMode == .local ? MoneyMindTheme.incomeSoft : MoneyMindTheme.accentSoft)
                            .clipShape(Capsule())
                    }

                    Picker("وضع التشغيل", selection: $viewModel.connectionMode) {
                        Text("محلي على الجهاز").tag(AppConnectionMode.local)
                        Text("خادم Backend API").tag(AppConnectionMode.remoteServer)
                    }
                    .pickerStyle(.segmented)

                    if viewModel.connectionMode == .local {
                        Text("يعمل فوراً على آيفونك بدون سيرفر خارجي مع حفظ مشفر على الجهاز وتحويل الصوت بالعراقية عبر Apple Speech.")
                            .font(.system(size: 12))
                            .foregroundStyle(MoneyMindTheme.textSecondary)
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("رابط خادم Backend API (HTTPS)")
                                .font(.system(size: 12))
                                .foregroundStyle(MoneyMindTheme.textSecondary)
                            TextField("https://moneymind-ai-backend.onrender.com", text: $viewModel.serverURL)
                                .keyboardType(.URL)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .padding(12)
                                .background(MoneyMindTheme.secondarySurface)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
                .appleCard(cornerRadius: 18, padding: 14)

                Text("Developed by Mohammed Bassem")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MoneyMindTheme.textTertiary)
                    .padding(.bottom, 20)
            }
            .padding(.horizontal, 20)
        }
        .background(MoneyMindTheme.background.ignoresSafeArea())
    }

    private func inputField(
        title: String,
        placeholder: String,
        icon: String,
        text: Binding<String>,
        keyboardType: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(MoneyMindTheme.textSecondary)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(MoneyMindTheme.textTertiary)
                TextField(placeholder, text: text)
                    .keyboardType(keyboardType)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(keyboardType == .emailAddress ? .never : .words)
            }
            .padding(14)
            .background(MoneyMindTheme.secondarySurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
