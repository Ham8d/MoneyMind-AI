import CryptoKit
import Foundation

/// Full on-device persistence & Arabic/Iraqi financial intelligence engine.
/// Enables MoneyMind AI to work immediately on a real iPhone without requiring
/// a remote server first, while preserving identical models and user-isolation rules.
@MainActor
final class LocalFinanceStore {
    static let shared = LocalFinanceStore()

    private struct StoredAccount: Codable {
        let user: UserProfile
        let passwordHash: String
        var settings: UserSettings
        var categories: [Category]
        var transactions: [Transaction]
        var memories: [FinancialMemory]
        var voiceSessions: [VoiceSession]
        var messages: [AssistantMessage]
    }

    private struct DatabaseBlob: Codable {
        var accounts: [StoredAccount] = []
    }

    private var db = DatabaseBlob()
    private let fileURL: URL
    private let activeUserDefaultsKey = "moneymind_local_active_user_id"

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = appSupport.appendingPathComponent("MoneyMindAI", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.fileURL = folder.appendingPathComponent("local_store.json")
        loadFromDisk()
    }

    // MARK: - Persistence

    private func loadFromDisk() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(DatabaseBlob.self, from: data) else {
            return
        }
        self.db = decoded
    }

    private func saveToDisk() {
        guard let data = try? JSONEncoder().encode(db) else { return }
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }

    private func hashPassword(_ raw: String) -> String {
        let digest = SHA256.hash(data: Data(raw.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func activeAccountIndex() throws -> Int {
        guard let activeId = UserDefaults.standard.string(forKey: activeUserDefaultsKey),
              let idx = db.accounts.firstIndex(where: { $0.user.id == activeId }) else {
            throw APIError.unauthorized("يرجى تسجيل الدخول للمتابعة")
        }
        return idx
    }

    /// Ensures a local profile exists immediately so the app opens directly without a login wall.
    func ensureDefaultLocalAccount() -> AuthResponse {
        if let activeId = UserDefaults.standard.string(forKey: activeUserDefaultsKey),
           let account = db.accounts.first(where: { $0.user.id == activeId }) {
            let token = "local-\(account.user.id)"
            KeychainManager.shared.saveTokens(accessToken: token, refreshToken: token)
            return AuthResponse(user: account.user, accessToken: token, refreshToken: token, settings: account.settings)
        }

        if let first = db.accounts.first {
            let token = "local-\(first.user.id)"
            UserDefaults.standard.set(first.user.id, forKey: activeUserDefaultsKey)
            KeychainManager.shared.saveTokens(accessToken: token, refreshToken: token)
            return AuthResponse(user: first.user, accessToken: token, refreshToken: token, settings: first.settings)
        }

        let now = DateHelpers.toISOString(Date())
        let userId = UUID().uuidString
        let user = UserProfile(
            id: userId,
            fullName: "محمد باسم",
            email: "local@moneymind.app",
            createdAt: now
        )
        let settings = UserSettings(
            defaultCurrency: "IQD",
            language: "ar",
            dialect: "ar-IQ",
            numberFormat: "western",
            faceIdEnabled: false
        )
        let account = StoredAccount(
            user: user,
            passwordHash: hashPassword("local-device-profile"),
            settings: settings,
            categories: Self.defaultCategories(now: now),
            transactions: [],
            memories: [],
            voiceSessions: [],
            messages: []
        )
        db.accounts.append(account)
        saveToDisk()

        let token = "local-\(userId)"
        UserDefaults.standard.set(userId, forKey: activeUserDefaultsKey)
        KeychainManager.shared.saveTokens(accessToken: token, refreshToken: token)
        return AuthResponse(user: user, accessToken: token, refreshToken: token, settings: settings)
    }

    // MARK: - Auth & Account

    func register(fullName: String, email: String, password: String, currency: String) throws -> AuthResponse {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if db.accounts.contains(where: { $0.user.email.lowercased() == cleanEmail }) {
            throw APIError.serverError(statusCode: 409, code: "EMAIL_EXISTS", message: "البريد الإلكتروني مسجل مسبقاً")
        }

        let now = DateHelpers.toISOString(Date())
        let userId = UUID().uuidString
        let user = UserProfile(id: userId, fullName: fullName.trimmingCharacters(in: .whitespacesAndNewlines), email: cleanEmail, createdAt: now)
        let settings = UserSettings(
            defaultCurrency: currency.uppercased(),
            language: "ar",
            dialect: "ar-IQ",
            numberFormat: "western",
            faceIdEnabled: false
        )

        let account = StoredAccount(
            user: user,
            passwordHash: hashPassword(password),
            settings: settings,
            categories: Self.defaultCategories(now: now),
            transactions: [],
            memories: [],
            voiceSessions: [],
            messages: []
        )

        db.accounts.append(account)
        saveToDisk()

        let token = "local-\(userId)"
        UserDefaults.standard.set(userId, forKey: activeUserDefaultsKey)
        KeychainManager.shared.saveTokens(accessToken: token, refreshToken: token)

        return AuthResponse(user: user, accessToken: token, refreshToken: token, settings: settings)
    }

    func login(email: String, password: String) throws -> AuthResponse {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let account = db.accounts.first(where: { $0.user.email.lowercased() == cleanEmail }),
              account.passwordHash == hashPassword(password) else {
            throw APIError.unauthorized("البريد الإلكتروني أو كلمة المرور غير صحيحة")
        }

        let token = "local-\(account.user.id)"
        UserDefaults.standard.set(account.user.id, forKey: activeUserDefaultsKey)
        KeychainManager.shared.saveTokens(accessToken: token, refreshToken: token)

        return AuthResponse(user: account.user, accessToken: token, refreshToken: token, settings: account.settings)
    }

    func fetchProfile() throws -> UserProfile {
        let idx = try activeAccountIndex()
        return db.accounts[idx].user
    }

    func logout() {
        UserDefaults.standard.removeObject(forKey: activeUserDefaultsKey)
        KeychainManager.shared.clearTokens()
    }

    func clearAllFinancialData() throws {
        let idx = try activeAccountIndex()
        db.accounts[idx].transactions = []
        db.accounts[idx].voiceSessions = []
        db.accounts[idx].messages = []
        db.accounts[idx].memories = []
        saveToDisk()
    }

    func deleteAccount() throws {
        let idx = try activeAccountIndex()
        db.accounts.remove(at: idx)
        saveToDisk()
        logout()
    }

    // MARK: - Settings

    func fetchSettings() throws -> UserSettings {
        let idx = try activeAccountIndex()
        return db.accounts[idx].settings
    }

    func updateSettings(
        defaultCurrency: String?,
        language: String?,
        dialect: String?,
        numberFormat: String?,
        faceIdEnabled: Bool?
    ) throws -> UserSettings {
        let idx = try activeAccountIndex()
        if let defaultCurrency { db.accounts[idx].settings.defaultCurrency = defaultCurrency.uppercased() }
        if let language { db.accounts[idx].settings.language = language }
        if let dialect { db.accounts[idx].settings.dialect = dialect }
        if let numberFormat { db.accounts[idx].settings.numberFormat = numberFormat }
        if let faceIdEnabled { db.accounts[idx].settings.faceIdEnabled = faceIdEnabled }
        saveToDisk()
        return db.accounts[idx].settings
    }

    // MARK: - Categories

    func fetchCategories(type: TransactionType?) throws -> [Category] {
        let idx = try activeAccountIndex()
        let all = db.accounts[idx].categories
        if let type {
            return all.filter { $0.type == type }
        }
        return all
    }

    func createCategory(nameAr: String, type: TransactionType, icon: String, colorHex: String) throws -> Category {
        let idx = try activeAccountIndex()
        let cat = Category(
            id: UUID().uuidString,
            nameAr: nameAr.trimmingCharacters(in: .whitespacesAndNewlines),
            nameEn: nameAr.trimmingCharacters(in: .whitespacesAndNewlines),
            type: type,
            icon: icon,
            colorHex: colorHex,
            isDefault: false,
            createdAt: DateHelpers.toISOString(Date())
        )
        db.accounts[idx].categories.append(cat)
        saveToDisk()
        return cat
    }

    // MARK: - Transactions

    func fetchTransactions(
        search: String?,
        type: TransactionType?,
        categoryId: String?,
        fromDate: Date?,
        toDate: Date?
    ) throws -> TransactionsListResponse {
        let idx = try activeAccountIndex()
        var items = db.accounts[idx].transactions

        if let type {
            items = items.filter { $0.type == type }
        }
        if let categoryId {
            items = items.filter { $0.category?.id == categoryId }
        }
        if let fromDate {
            items = items.filter { $0.parsedDate >= fromDate }
        }
        if let toDate {
            items = items.filter { $0.parsedDate <= toDate }
        }
        if let search, !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let needle = Self.normalizeArabicPhrase(search)
            items = items.filter { tx in
                Self.normalizeArabicPhrase(tx.description).contains(needle)
                    || Self.normalizeArabicPhrase(tx.merchantName ?? "").contains(needle)
                    || Self.normalizeArabicPhrase(tx.category?.nameAr ?? "").contains(needle)
                    || Self.normalizeArabicPhrase(tx.notes ?? "").contains(needle)
            }
        }

        items.sort { $0.parsedDate > $1.parsedDate }
        return TransactionsListResponse(items: items, total: items.count)
    }

    func createTransaction(_ payload: CreateTransactionPayload, source: String = "manual", voiceSessionId: String? = nil) throws -> Transaction {
        let idx = try activeAccountIndex()
        let now = DateHelpers.toISOString(Date())
        let catSummary = db.accounts[idx].categories
            .first(where: { $0.id == payload.categoryId })
            .map { TransactionCategorySummary(id: $0.id, nameAr: $0.nameAr, nameEn: $0.nameEn, icon: $0.icon, colorHex: $0.colorHex) }

        let tx = Transaction(
            id: UUID().uuidString,
            type: payload.type,
            amount: payload.amount,
            currency: payload.currency.uppercased(),
            description: payload.description.trimmingCharacters(in: .whitespacesAndNewlines),
            merchantName: payload.merchantName,
            transactionDate: payload.transactionDate,
            source: source,
            voiceSessionId: voiceSessionId,
            notes: payload.notes,
            category: catSummary,
            createdAt: now,
            updatedAt: now
        )
        db.accounts[idx].transactions.insert(tx, at: 0)
        saveToDisk()
        return tx
    }

    func updateTransaction(id: String, payload: UpdateTransactionPayload) throws -> Transaction {
        let idx = try activeAccountIndex()
        guard let txIdx = db.accounts[idx].transactions.firstIndex(where: { $0.id == id }) else {
            throw APIError.serverError(statusCode: 404, code: "NOT_FOUND", message: "العملية غير موجودة")
        }
        let old = db.accounts[idx].transactions[txIdx]
        let catId = payload.categoryId ?? old.category?.id
        let catSummary = db.accounts[idx].categories
            .first(where: { $0.id == catId })
            .map { TransactionCategorySummary(id: $0.id, nameAr: $0.nameAr, nameEn: $0.nameEn, icon: $0.icon, colorHex: $0.colorHex) }

        let updated = Transaction(
            id: old.id,
            type: payload.type ?? old.type,
            amount: payload.amount ?? old.amount,
            currency: (payload.currency ?? old.currency).uppercased(),
            description: payload.description ?? old.description,
            merchantName: payload.merchantName ?? old.merchantName,
            transactionDate: payload.transactionDate ?? old.transactionDate,
            source: old.source,
            voiceSessionId: old.voiceSessionId,
            notes: payload.notes ?? old.notes,
            category: catSummary,
            createdAt: old.createdAt,
            updatedAt: DateHelpers.toISOString(Date())
        )
        db.accounts[idx].transactions[txIdx] = updated
        saveToDisk()
        return updated
    }

    func deleteTransaction(id: String) throws {
        let idx = try activeAccountIndex()
        db.accounts[idx].transactions.removeAll { $0.id == id }
        saveToDisk()
    }

    // MARK: - Financial Memories

    func fetchMemories() throws -> [FinancialMemory] {
        let idx = try activeAccountIndex()
        return db.accounts[idx].memories.sorted { $0.usageCount > $1.usageCount }
    }

    func saveMemory(phrase: String, category: Category, memoryType: String = "merchant_category") throws -> FinancialMemory {
        let idx = try activeAccountIndex()
        let clean = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = DateHelpers.toISOString(Date())
        let normKey = Self.normalizeArabicPhrase(clean)

        if let existingIdx = db.accounts[idx].memories.firstIndex(where: { Self.normalizeArabicPhrase($0.keyPhrase) == normKey }) {
            let old = db.accounts[idx].memories[existingIdx]
            let updated = FinancialMemory(
                id: old.id,
                memoryType: memoryType,
                keyPhrase: clean,
                valueJson: FinancialMemoryValue(categoryId: category.id, categoryName: category.nameAr, type: category.type.rawValue, currency: db.accounts[idx].settings.defaultCurrency),
                confidence: 1.0,
                usageCount: old.usageCount + 1,
                lastUsedAt: now,
                createdAt: old.createdAt
            )
            db.accounts[idx].memories[existingIdx] = updated
            saveToDisk()
            return updated
        }

        let created = FinancialMemory(
            id: UUID().uuidString,
            memoryType: memoryType,
            keyPhrase: clean,
            valueJson: FinancialMemoryValue(categoryId: category.id, categoryName: category.nameAr, type: category.type.rawValue, currency: db.accounts[idx].settings.defaultCurrency),
            confidence: 1.0,
            usageCount: 1,
            lastUsedAt: now,
            createdAt: now
        )
        db.accounts[idx].memories.insert(created, at: 0)
        saveToDisk()
        return created
    }

    func deleteMemory(id: String) throws {
        let idx = try activeAccountIndex()
        db.accounts[idx].memories.removeAll { $0.id == id }
        saveToDisk()
    }

    // MARK: - Voice Processing (Review -> Clarify -> Confirm -> Learn)

    func parseTranscript(_ transcript: String, durationSeconds: Double? = nil) throws -> VoiceSession {
        let idx = try activeAccountIndex()
        let account = db.accounts[idx]
        let (drafts, needsClarification, question) = Self.extractDrafts(
            from: transcript,
            defaultCurrency: account.settings.defaultCurrency,
            categories: account.categories,
            memories: account.memories
        )

        let session = VoiceSession(
            id: UUID().uuidString,
            transcript: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            languageDetected: "ar",
            drafts: drafts,
            needsClarification: needsClarification,
            clarificationQuestion: question,
            status: needsClarification ? "needs_clarification" : "pending_review",
            durationSeconds: durationSeconds,
            createdAt: DateHelpers.toISOString(Date()),
            confirmedAt: nil
        )
        db.accounts[idx].voiceSessions.insert(session, at: 0)
        saveToDisk()
        return session
    }

    func clarifySession(sessionId: String, clarification: String) throws -> VoiceSession {
        let idx = try activeAccountIndex()
        guard let sIdx = db.accounts[idx].voiceSessions.firstIndex(where: { $0.id == sessionId }) else {
            throw APIError.serverError(statusCode: 404, code: "NOT_FOUND", message: "الجلسة الصوتية غير موجودة")
        }
        let old = db.accounts[idx].voiceSessions[sIdx]
        let combined = "\(old.transcript) (\(clarification.trimmingCharacters(in: .whitespacesAndNewlines)))"
        let (drafts, needsClarification, question) = Self.extractDrafts(
            from: combined,
            defaultCurrency: db.accounts[idx].settings.defaultCurrency,
            categories: db.accounts[idx].categories,
            memories: db.accounts[idx].memories
        )
        let updated = VoiceSession(
            id: old.id,
            transcript: combined,
            languageDetected: "ar",
            drafts: drafts,
            needsClarification: needsClarification,
            clarificationQuestion: question,
            status: needsClarification ? "needs_clarification" : "pending_review",
            durationSeconds: old.durationSeconds,
            createdAt: old.createdAt,
            confirmedAt: nil
        )
        db.accounts[idx].voiceSessions[sIdx] = updated
        saveToDisk()
        return updated
    }

    func confirmVoiceSession(sessionId: String, items: [ApprovedDraftItemPayload]) throws -> ConfirmVoiceSessionResponse {
        let idx = try activeAccountIndex()
        guard let sIdx = db.accounts[idx].voiceSessions.firstIndex(where: { $0.id == sessionId }) else {
            throw APIError.serverError(statusCode: 404, code: "NOT_FOUND", message: "الجلسة الصوتية غير موجودة")
        }

        let originalDrafts = db.accounts[idx].voiceSessions[sIdx].drafts
        var saved: [Transaction] = []
        var learnedCount = 0

        for (i, item) in items.enumerated() {
            let tx = try createTransaction(
                CreateTransactionPayload(
                    type: item.type,
                    amount: item.amount,
                    currency: item.currency,
                    categoryId: item.categoryId,
                    description: item.description,
                    merchantName: item.merchantName,
                    transactionDate: item.transactionDate,
                    notes: item.notes
                ),
                source: "voice",
                voiceSessionId: sessionId
            )
            saved.append(tx)

            if item.rememberMerchant,
               let catId = item.categoryId,
               let cat = db.accounts[idx].categories.first(where: { $0.id == catId }) {
                let changedCategory = i < originalDrafts.count && originalDrafts[i].categoryId != catId
                let key = (item.merchantName?.isEmpty == false ? item.merchantName! : item.description)
                if (changedCategory || item.merchantName != nil) && key.count >= 2 {
                    _ = try saveMemory(phrase: key, category: cat, memoryType: changedCategory ? "correction" : "merchant_category")
                    learnedCount += 1
                }
            }
        }

        let old = db.accounts[idx].voiceSessions[sIdx]
        db.accounts[idx].voiceSessions[sIdx] = VoiceSession(
            id: old.id,
            transcript: old.transcript,
            languageDetected: old.languageDetected,
            drafts: old.drafts,
            needsClarification: false,
            clarificationQuestion: nil,
            status: "confirmed",
            durationSeconds: old.durationSeconds,
            createdAt: old.createdAt,
            confirmedAt: DateHelpers.toISOString(Date())
        )
        saveToDisk()

        return ConfirmVoiceSessionResponse(sessionId: sessionId, savedTransactions: saved, learnedMemoriesCount: learnedCount)
    }

    func cancelVoiceSession(sessionId: String) {
        guard let idx = try? activeAccountIndex(),
              let sIdx = db.accounts[idx].voiceSessions.firstIndex(where: { $0.id == sessionId }) else { return }
        let old = db.accounts[idx].voiceSessions[sIdx]
        db.accounts[idx].voiceSessions[sIdx] = VoiceSession(
            id: old.id,
            transcript: old.transcript,
            languageDetected: old.languageDetected,
            drafts: old.drafts,
            needsClarification: old.needsClarification,
            clarificationQuestion: old.clarificationQuestion,
            status: "cancelled",
            durationSeconds: old.durationSeconds,
            createdAt: old.createdAt,
            confirmedAt: nil
        )
        saveToDisk()
    }

    // MARK: - Dashboard & Analytics (100% Programmatic)

    func fetchDashboard() throws -> DashboardResponse {
        let idx = try activeAccountIndex()
        let account = db.accounts[idx]
        let txs = account.transactions
        let cal = Calendar.current
        let now = Date()

        let totalIncome = txs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
        let totalExpense = txs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }

        let monthTxs = txs.filter { cal.isDate($0.parsedDate, equalTo: now, toGranularity: .month) }
        let monthIncome = monthTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
        let monthExpense = monthTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }

        let dayFmt = DateFormatter()
        dayFmt.dateFormat = "yyyy-MM-dd"
        var dailyPoints: [DailyActivityPoint] = []
        for offset in stride(from: -13, through: 0, by: 1) {
            if let day = cal.date(byAdding: .day, value: offset, to: now) {
                let dayTxs = txs.filter { cal.isDate($0.parsedDate, inSameDayAs: day) }
                dailyPoints.append(DailyActivityPoint(
                    date: dayFmt.string(from: day),
                    income: dayTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount },
                    expense: dayTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
                ))
            }
        }

        let recent = Array(txs.sorted { $0.parsedDate > $1.parsedDate }.prefix(6))

        return DashboardResponse(
            currency: account.settings.defaultCurrency,
            totals: FinancialTotals(totalIncome: totalIncome, totalExpense: totalExpense, balance: totalIncome - totalExpense),
            thisMonth: MonthSummary(income: monthIncome, expense: monthExpense, net: monthIncome - monthExpense, transactionCount: monthTxs.count),
            recentTransactions: recent,
            activityChart: dailyPoints
        )
    }

    func fetchAnalytics(months: Int) throws -> AnalyticsResponse {
        let idx = try activeAccountIndex()
        let account = db.accounts[idx]
        let txs = account.transactions
        let cal = Calendar.current
        let now = Date()
        let safeMonths = max(1, min(months, 12))

        let ymFmt = DateFormatter()
        ymFmt.dateFormat = "yyyy-MM"
        let arMonthFmt = DateFormatter()
        arMonthFmt.locale = Locale(identifier: "ar_IQ")
        arMonthFmt.dateFormat = "MMMM yyyy"

        var series: [MonthlyPoint] = []
        for offset in stride(from: -(safeMonths - 1), through: 0, by: 1) {
            if let monthDate = cal.date(byAdding: .month, value: offset, to: now) {
                let mTxs = txs.filter { cal.isDate($0.parsedDate, equalTo: monthDate, toGranularity: .month) }
                let inc = mTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
                let exp = mTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
                series.append(MonthlyPoint(
                    month: ymFmt.string(from: monthDate),
                    labelAr: ArabicNumberConverter.toWesternDigits(arMonthFmt.string(from: monthDate)),
                    income: inc,
                    expense: exp,
                    net: inc - exp
                ))
            }
        }

        let curMonthTxs = txs.filter { cal.isDate($0.parsedDate, equalTo: now, toGranularity: .month) }
        let prevDate = cal.date(byAdding: .month, value: -1, to: now) ?? now
        let prevMonthTxs = txs.filter { cal.isDate($0.parsedDate, equalTo: prevDate, toGranularity: .month) }

        let curInc = curMonthTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
        let curExp = curMonthTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
        let prevInc = prevMonthTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
        let prevExp = prevMonthTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }

        let expChange: Double? = prevExp > 0 ? ((curExp - prevExp) / prevExp) * 100.0 : nil
        let incChange: Double? = prevInc > 0 ? ((curInc - prevInc) / prevInc) * 100.0 : nil

        let periodStart = cal.date(byAdding: .month, value: -(safeMonths - 1), to: cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now) ?? now
        let periodTxs = txs.filter { $0.parsedDate >= periodStart }

        let expBreakdown = Self.breakdown(transactions: periodTxs.filter { $0.type == .expense })
        let incBreakdown = Self.breakdown(transactions: periodTxs.filter { $0.type == .income })

        return AnalyticsResponse(
            currency: account.settings.defaultCurrency,
            periodMonths: safeMonths,
            monthlyComparison: MonthlyComparison(
                currentMonthIncome: curInc,
                currentMonthExpense: curExp,
                previousMonthIncome: prevInc,
                previousMonthExpense: prevExp,
                expenseChangePercent: expChange,
                incomeChangePercent: incChange
            ),
            monthlySeries: series,
            expenseByCategory: expBreakdown,
            incomeByCategory: incBreakdown,
            topSpendingCategories: Array(expBreakdown.prefix(5))
        )
    }

    // MARK: - AI Assistant (Real Local Programmatic Data + Memory Learning)

    func fetchMessages() throws -> [AssistantMessage] {
        let idx = try activeAccountIndex()
        return db.accounts[idx].messages
    }

    func clearMessages() throws {
        let idx = try activeAccountIndex()
        db.accounts[idx].messages = []
        saveToDisk()
    }

    func sendAssistantMessage(_ text: String) throws -> SendAssistantMessageResponse {
        let idx = try activeAccountIndex()
        let account = db.accounts[idx]
        let now = DateHelpers.toISOString(Date())

        let userMsg = AssistantMessage(id: UUID().uuidString, role: "user", content: text, computedMetrics: nil, createdAt: now)
        db.accounts[idx].messages.append(userMsg)

        let metrics = computeMetrics(for: account, question: text)
        let replyText: String

        if let learned = tryLearnMemory(accountIndex: idx, message: text) {
            replyText = learned
        } else {
            replyText = buildAnswer(question: text, metrics: metrics, topCategories: Self.breakdown(transactions: account.transactions.filter { $0.type == .expense }))
        }

        let assistantMsg = AssistantMessage(
            id: UUID().uuidString,
            role: "assistant",
            content: replyText,
            computedMetrics: metrics,
            createdAt: DateHelpers.toISOString(Date())
        )
        db.accounts[idx].messages.append(assistantMsg)
        saveToDisk()

        return SendAssistantMessageResponse(userMessage: userMsg, assistantMessage: assistantMsg, usedAIModel: "local-verified-engine")
    }

    private func tryLearnMemory(accountIndex idx: Int, message: String) -> String? {
        let pattern = #"(?:تذكر\s+(?:ان|أن)\s+)?(?:كلمة\s+)?[«"']?(.+?)[»"']?\s+(?:يصنف|تصنف|تتبع|يتبع|يندرج|تندرج|صنفه|صنفها)?\s*(?:ضمن|تحت|في\s+تصنيف)\s+[«"']?(.+?)[»"']?[.!؟]?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: message, range: NSRange(message.startIndex..., in: message)),
              let phraseRange = Range(match.range(at: 1), in: message),
              let catRange = Range(match.range(at: 2), in: message) else {
            return nil
        }

        let phrase = String(message[phraseRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        let targetCat = String(message[catRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard phrase.count >= 2, targetCat.count >= 2 else { return nil }

        let normTarget = Self.normalizeArabicPhrase(targetCat)
        let matchedCat = db.accounts[idx].categories.first {
            Self.normalizeArabicPhrase($0.nameAr).contains(normTarget) || normTarget.contains(Self.normalizeArabicPhrase($0.nameAr))
        } ?? db.accounts[idx].categories.first

        guard let cat = matchedCat else { return nil }
        _ = try? saveMemory(phrase: phrase, category: cat, memoryType: "merchant_category")
        return "تم حفظ ذلك في ذاكرتك المالية الخاصة. من الآن فصاعداً سأصنّف «\(phrase)» تلقائياً ضمن «\(cat.nameAr)»."
    }

    private func computeMetrics(for account: StoredAccount, question: String) -> AssistantComputedMetrics {
        let txs = account.transactions
        let cal = Calendar.current
        let now = Date()
        let weekAgo = cal.date(byAdding: .day, value: -7, to: now) ?? now
        let prevMonth = cal.date(byAdding: .month, value: -1, to: now) ?? now

        let allInc = txs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
        let allExp = txs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }

        let weekTxs = txs.filter { $0.parsedDate >= weekAgo }
        let monthTxs = txs.filter { cal.isDate($0.parsedDate, equalTo: now, toGranularity: .month) }
        let prevMonthTxs = txs.filter { cal.isDate($0.parsedDate, equalTo: prevMonth, toGranularity: .month) }

        let monthExp = monthTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
        let prevExp = prevMonthTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }

        let normQ = Self.normalizeArabicPhrase(question)
        let stopwords: Set<String> = ["مصروفات", "ايرادات", "اخري", "والمواصلات", "والطعام"]
        var matchedCatQuery: AssistantMatchedCategory? = nil

        for cat in account.categories {
            let tokens = Self.normalizeArabicPhrase(cat.nameAr)
                .split(separator: " ")
                .map { String($0) }
                .filter { $0.count >= 3 && !stopwords.contains($0) }
            let hit = normQ.contains(Self.normalizeArabicPhrase(cat.nameAr)) || tokens.contains { tok in
                let stem = tok.hasPrefix("ال") ? String(tok.dropFirst(2)) : tok
                return stem.count >= 3 && !stopwords.contains(stem) && normQ.contains(stem)
            }
            if hit {
                let catTxs = txs.filter { $0.category?.id == cat.id }
                let catWeek = catTxs.filter { $0.parsedDate >= weekAgo }.reduce(0) { $0 + $1.amount }
                let catMonthTxs = catTxs.filter { cal.isDate($0.parsedDate, equalTo: now, toGranularity: .month) }
                let catMonth = catMonthTxs.reduce(0) { $0 + $1.amount }
                let catAll = catTxs.reduce(0) { $0 + $1.amount }
                matchedCatQuery = AssistantMatchedCategory(
                    categoryNameAr: cat.nameAr,
                    thisWeekExpense: catWeek,
                    thisMonthExpense: catMonth,
                    allTimeExpense: catAll,
                    transactionCountThisMonth: catMonthTxs.count
                )
                break
            }
        }

        return AssistantComputedMetrics(
            currency: account.settings.defaultCurrency,
            allTime: AssistantAllTimeStats(totalIncome: allInc, totalExpense: allExp, balance: allInc - allExp, transactionCount: txs.count),
            thisWeek: AssistantPeriodStats(
                income: weekTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount },
                expense: weekTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount },
                transactionCount: weekTxs.count
            ),
            thisMonth: AssistantPeriodStats(
                income: monthTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount },
                expense: monthExp,
                transactionCount: monthTxs.count
            ),
            lastMonth: AssistantPeriodStats(
                income: prevMonthTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount },
                expense: prevExp,
                transactionCount: prevMonthTxs.count
            ),
            monthExpenseDelta: monthExp - prevExp,
            monthExpenseDeltaPercent: prevExp > 0 ? ((monthExp - prevExp) / prevExp) * 100.0 : nil,
            matchedCategoryQuery: matchedCatQuery
        )
    }

    private func buildAnswer(question: String, metrics: AssistantComputedMetrics, topCategories: [CategoryBreakdownItem]) -> String {
        let norm = Self.normalizeArabicPhrase(question)
        let fmt: (Double) -> String = { CurrencyFormatter.format($0, currency: metrics.currency) }

        if let cat = metrics.matchedCategoryQuery {
            if norm.contains("اسبوع") {
                return "صرفت على «\(cat.categoryNameAr)» خلال هذا الأسبوع \(fmt(cat.thisWeekExpense))."
            }
            return "إجمالي مصروفاتك على «\(cat.categoryNameAr)» هذا الشهر هو \(fmt(cat.thisMonthExpense)) (\(cat.transactionCountThisMonth) عمليات)، والإجمالي الكلي \(fmt(cat.allTimeExpense))."
        }

        if norm.contains("قارن") || norm.contains("الشهر الماضي") {
            let diff = metrics.monthExpenseDelta
            let trend = diff > 0 ? "زيادة بمقدار" : (diff < 0 ? "انخفاض بمقدار" : "مساوٍ لـ")
            let pct = metrics.monthExpenseDeltaPercent.map { String(format: " (%.1f%%)", abs($0)) } ?? ""
            return "مقارنة المصروفات:\n• هذا الشهر: \(fmt(metrics.thisMonth.expense))\n• الشهر الماضي: \(fmt(metrics.lastMonth.expense))\n• الفرق: \(trend) \(fmt(abs(diff)))\(pct)."
        }

        if norm.contains("اكثر") || norm.contains("اعلى") {
            guard let top = topCategories.first else {
                return "لا توجد مصروفات مسجلة بعد لتحديد أكثر تصنيف إنفاقاً."
            }
            return "أكثر تصنيف تنفق عليه هو «\(top.categoryNameAr)» بإجمالي \(fmt(top.totalAmount)) (\(String(format: "%.1f", top.percentage))% من مصروفاتك)."
        }

        if norm.contains("ايراد") || norm.contains("راتب") || norm.contains("دخل") {
            return "مجموع إيراداتك الكلي هو \(fmt(metrics.allTime.totalIncome))، منها \(fmt(metrics.thisMonth.income)) خلال هذا الشهر."
        }

        if norm.contains("اسبوع") {
            return "صرفت خلال آخر 7 أيام مبلغ \(fmt(metrics.thisWeek.expense)) (من أصل \(metrics.thisWeek.transactionCount) عمليات)."
        }

        return "ملخصك المالي الحقيقي:\n• إجمالي الإيرادات: \(fmt(metrics.allTime.totalIncome))\n• إجمالي المصروفات: \(fmt(metrics.allTime.totalExpense))\n• الرصيد الصافي: \(fmt(metrics.allTime.balance))\n• مصروفات هذا الشهر: \(fmt(metrics.thisMonth.expense))"
    }

    // MARK: - Arabic & Iraqi Dialect Extraction Engine

    private static func normalizeArabicPhrase(_ text: String) -> String {
        let western = ArabicNumberConverter.toWesternDigits(text).lowercased()
        return western
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ى", with: "ي")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseArabicAmount(_ clause: String) -> Double? {
        let norm = normalizeArabicPhrase(clause)

        if let m = firstMatch(pattern: #"(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return base * 1_000_000
        }
        if let m = firstMatch(pattern: #"(\d+(?:[.,]\d+)?)\s*(?:الف|الاف)"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return base * 1_000
        }

        let wordNumbers: [(String, Double)] = [
            (#"مليون\s*و\s*نص[ف]?"#, 1_500_000),
            (#"مليونين"#, 2_000_000),
            (#"نص[ف]?\s*مليون"#, 500_000),
            (#"ربع\s*مليون"#, 250_000),
            (#"مليون"#, 1_000_000),
            (#"عشر[هة]?\s*الاف"#, 10_000),
            (#"خمس[هة]?\s*الاف"#, 5_000),
            (#"ثلاث[هة]?\s*الاف"#, 3_000),
            (#"اربع[هة]?\s*الاف"#, 4_000),
            (#"عشرين\s*الف"#, 20_000),
            (#"خمس[هة]?\s*و\s*عشرين\s*الف"#, 25_000),
            (#"ثلاثين\s*الف"#, 30_000),
            (#"خمسين\s*الف"#, 50_000),
            (#"خمس[هة]?\s*و\s*سبعين\s*الف"#, 75_000),
            (#"م[يئ][هة]?\s*الف"#, 100_000),
            (#"الفين"#, 2_000),
            (#"الف\s*و\s*نص[ف]?"#, 1_500)
        ]

        for (pat, val) in wordNumbers {
            if matches(pattern: pat, in: norm) { return val }
        }

        if let m = firstMatch(pattern: #"(?:^|\s|بـ|ب)(\d{1,3}(?:,\d{3})+|\d+(?:\.\d+)?)(?=\s|$|دينار|دولار|ريال|درهم|يورو)"#, in: norm),
           let val = Double(m.replacingOccurrences(of: ",", with: "")), val > 0 {
            return val
        }
        return nil
    }

    private static func extractDrafts(
        from transcript: String,
        defaultCurrency: String,
        categories: [Category],
        memories: [FinancialMemory]
    ) -> ([VoiceDraftTransaction], Bool, String?) {
        let cleaned = ArabicNumberConverter.toWesternDigits(transcript).trimmingCharacters(in: .whitespacesAndNewlines)
        let nowIso = DateHelpers.toISOString(Date())

        let splitRegex = try? NSRegularExpression(pattern: #"(?:\s*[،,\n؛;]\s*|\s+و(?=(?:اشتريت|دفعت|صرفت|استلمت|قبضت|شريت|حصلت|اجاني)(?:\s|$)))"#)
        var clauses: [String] = []
        if let splitRegex {
            let ns = cleaned as NSString
            let matches = splitRegex.matches(in: cleaned, range: NSRange(location: 0, length: ns.length))
            var lastEnd = 0
            for m in matches {
                let sub = ns.substring(with: NSRange(location: lastEnd, length: m.range.location - lastEnd)).trimmingCharacters(in: .whitespaces)
                if sub.count > 2 { clauses.append(sub) }
                lastEnd = m.range.location + m.range.length
            }
            let tail = ns.substring(from: lastEnd).trimmingCharacters(in: .whitespaces)
            if tail.count > 2 { clauses.append(tail) }
        }
        if clauses.isEmpty { clauses = [cleaned] }

        var drafts: [VoiceDraftTransaction] = []
        var missingClauses: [String] = []

        for (index, clause) in clauses.enumerated() {
            let norm = normalizeArabicPhrase(clause)
            var txType: TransactionType = matches(pattern: #"(استلمت|راتب|راتبي|قبضت|حصلت|اجاني|دخل|مكافا|ارباح|من العمل)"#, in: norm) ? .income : .expense
            let amount = parseArabicAmount(clause)
            let currency = matches(pattern: #"(دولار|ورق[هة]?|usd|\$)"#, in: norm) ? "USD" : defaultCurrency

            var matchedCategory: Category? = nil
            var matchedMerchant: String? = nil
            var matchedMemoryId: String? = nil

            for mem in memories {
                let normKey = normalizeArabicPhrase(mem.keyPhrase)
                if normKey.count >= 2 && norm.contains(normKey) {
                    matchedCategory = categories.first(where: { $0.id == mem.valueJson.categoryId || $0.nameAr == mem.valueJson.categoryName })
                    matchedMerchant = mem.keyPhrase
                    matchedMemoryId = mem.id
                    if mem.valueJson.type == "income" { txType = .income }
                    if mem.valueJson.type == "expense" { txType = .expense }
                    break
                }
            }

            if matchedCategory == nil {
                let hints: [(String, String)] = [
                    (#"(غداء|عشاء|فطور|مطعم|اكل|شاورما|كباب|بيتزا)"#, "المطاعم والطعام"),
                    (#"(بنزين|وقود|تاكسي|كريم|تكسي|سياره|مواصلات)"#, "الوقود والمواصلات"),
                    (#"(ملابس|حذاء|تسوق|مول|سوق|عطر)"#, "التسوق والملابس"),
                    (#"(سوبرماركت|بقاله|خضار|مسواك|مسواق)"#, "السوبرماركت"),
                    (#"(فاتوره|كهرباء|مولده|ايجار|سكن)"#, "الفواتير والسكن"),
                    (#"(دواء|صيدليه|دكتور|طبيب|علاج)"#, "الصحة والعلاج"),
                    (#"(قهوه|كوفي|كافيه|ترفيه)"#, "الترفيه والقهوة"),
                    (#"(انترنت|رصيد|اتصالات|زين|اسياسيل)"#, "الاتصالات والإنترنت"),
                    (#"(راتب|راتبي|معاش)"#, "الراتب"),
                    (#"(من العمل|مشروع|عمل حر|عميل|شغل)"#, "العمل الحر والمشاريع")
                ]
                for (pat, catName) in hints where matches(pattern: pat, in: norm) {
                    matchedCategory = categories.first(where: { $0.nameAr == catName })
                    break
                }
            }

            if matchedCategory == nil {
                matchedCategory = categories.first(where: { $0.type == txType && $0.nameAr.contains("أخرى") }) ?? categories.first(where: { $0.type == txType })
            }

            if amount == nil {
                missingClauses.append(clause)
            }

            drafts.append(VoiceDraftTransaction(
                tempId: "draft-\(index + 1)",
                type: txType,
                amount: amount,
                currency: currency,
                categoryId: matchedCategory?.id,
                categoryName: matchedCategory?.nameAr ?? (txType == .income ? "إيرادات أخرى" : "مصروفات أخرى"),
                description: clause,
                merchantName: matchedMerchant,
                transactionDate: nowIso,
                confidence: amount != nil ? 0.88 : 0.4,
                matchedMemoryId: matchedMemoryId
            ))
        }

        let needsClarification = !missingClauses.isEmpty
        let question = needsClarification ? "المبلغ غير واضح في: «\(missingClauses.joined(separator: " ، "))». كم كان المبلغ بالضبط؟" : nil
        return (drafts, needsClarification, question)
    }

    private static func breakdown(transactions: [Transaction]) -> [CategoryBreakdownItem] {
        let total = transactions.reduce(0) { $0 + $1.amount }
        let grouped = Dictionary(grouping: transactions) { $0.category?.id ?? "uncategorized" }
        return grouped.map { (_, items) in
            let sum = items.reduce(0) { $0 + $1.amount }
            let cat = items.first?.category
            return CategoryBreakdownItem(
                categoryId: cat?.id,
                categoryNameAr: cat?.nameAr ?? "غير مصنف",
                categoryNameEn: cat?.nameEn ?? "Uncategorized",
                icon: cat?.icon ?? "tag.fill",
                colorHex: cat?.colorHex ?? "#64748B",
                totalAmount: sum,
                transactionCount: items.count,
                percentage: total > 0 ? (sum / total) * 100.0 : 0
            )
        }.sorted { $0.totalAmount > $1.totalAmount }
    }

    private static func matches(pattern: String, in text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func firstMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    private static func defaultCategories(now: String) -> [Category] {
        let specs: [(String, String, TransactionType, String, String)] = [
            ("المطاعم والطعام", "Food & Dining", .expense, "fork.knife", "#F97316"),
            ("الوقود والمواصلات", "Fuel & Transport", .expense, "fuelpump.fill", "#0EA5E9"),
            ("التسوق والملابس", "Shopping & Clothing", .expense, "bag.fill", "#EC4899"),
            ("السوبرماركت", "Groceries", .expense, "cart.fill", "#22C55E"),
            ("الفواتير والسكن", "Bills & Housing", .expense, "house.fill", "#6366F1"),
            ("الصحة والعلاج", "Health & Medical", .expense, "cross.case.fill", "#EF4444"),
            ("الترفيه والقهوة", "Entertainment & Cafe", .expense, "cup.and.saucer.fill", "#A855F7"),
            ("التعليم والتطوير", "Education", .expense, "book.fill", "#14B8A6"),
            ("الاتصالات والإنترنت", "Telecom & Internet", .expense, "wifi", "#3B82F6"),
            ("مصروفات أخرى", "Other Expenses", .expense, "ellipsis.circle.fill", "#64748B"),
            ("الراتب", "Salary", .income, "banknote.fill", "#10B981"),
            ("العمل الحر والمشاريع", "Freelance & Work", .income, "briefcase.fill", "#059669"),
            ("الأرباح والاستثمار", "Investments & Profits", .income, "chart.line.uptrend.xyaxis", "#0D9488"),
            ("هدايا ومكافآت", "Gifts & Bonuses", .income, "gift.fill", "#16A34A"),
            ("إيرادات أخرى", "Other Income", .income, "plus.circle.fill", "#34D399")
        ]
        return specs.map { Category(id: UUID().uuidString, nameAr: $0.0, nameEn: $0.1, type: $0.2, icon: $0.3, colorHex: $0.4, isDefault: true, createdAt: now) }
    }
}
