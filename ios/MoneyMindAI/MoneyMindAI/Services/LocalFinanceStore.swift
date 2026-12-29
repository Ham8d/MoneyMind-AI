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

    func updateUserProfileName(_ newName: String) throws -> UserProfile {
        let idx = try activeAccountIndex()
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 2 else {
            throw APIError.serverError(statusCode: 400, code: "INVALID_NAME", message: "يرجى إدخال اسم من حرفين على الأقل")
        }
        let old = db.accounts[idx].user
        let updated = UserProfile(id: old.id, fullName: cleaned, email: old.email, createdAt: old.createdAt)
        db.accounts[idx] = StoredAccount(
            user: updated,
            passwordHash: db.accounts[idx].passwordHash,
            settings: db.accounts[idx].settings,
            categories: db.accounts[idx].categories,
            transactions: db.accounts[idx].transactions,
            memories: db.accounts[idx].memories,
            voiceSessions: db.accounts[idx].voiceSessions,
            messages: db.accounts[idx].messages
        )
        saveToDisk()
        return updated
    }

    func fetchAccountStats() -> (transactionsCount: Int, memoriesCount: Int, categoriesCount: Int) {
        guard let idx = try? activeAccountIndex() else { return (0, 0, 0) }
        let acc = db.accounts[idx]
        return (acc.transactions.count, acc.memories.count, acc.categories.count)
    }

    func fetchBudgetStatus() -> BudgetStatusSummary {
        let weeklyLimit = AppPreferences.weeklyBudgetLimit
        let monthlyLimit = AppPreferences.monthlyBudgetLimit
        guard let idx = try? activeAccountIndex() else {
            return BudgetStatusSummary(
                currency: "IQD",
                weeklySpent: 0,
                weeklyLimit: weeklyLimit,
                monthlySpent: 0,
                monthlyLimit: monthlyLimit
            )
        }
        let acc = db.accounts[idx]
        let cal = Calendar.current
        let now = Date()
        let startOfToday = cal.startOfDay(for: now)
        let weekStart = cal.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday

        let expenses = acc.transactions.filter { $0.type == .expense }
        let weeklySpent = expenses
            .filter { $0.parsedDate >= weekStart }
            .reduce(0) { $0 + $1.amount }
        let monthlySpent = expenses
            .filter { cal.isDate($0.parsedDate, equalTo: now, toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }

        return BudgetStatusSummary(
            currency: acc.settings.defaultCurrency,
            weeklySpent: weeklySpent,
            weeklyLimit: weeklyLimit,
            monthlySpent: monthlySpent,
            monthlyLimit: monthlyLimit
        )
    }

    func exportTransactionsCSV() -> String {
        let bom = "\u{FEFF}"
        var lines = ["التاريخ,النوع,المبلغ,العملة,التصنيف,الوصف,المتجر,المصدر"]
        guard let idx = try? activeAccountIndex() else { return bom + lines.joined(separator: "\n") }
        let sorted = db.accounts[idx].transactions.sorted { $0.parsedDate > $1.parsedDate }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm"

        func esc(_ value: String) -> String {
            let safe = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(safe)\""
        }

        for tx in sorted {
            let dateStr = fmt.string(from: tx.parsedDate)
            let typeAr = tx.type == .income ? "إيراد" : "مصروف"
            let amountStr = String(format: "%.0f", tx.amount)
            let catName = tx.category?.nameAr ?? "غير مصنف"
            let merchant = tx.merchantName ?? ""
            let sourceAr = tx.source == "voice" ? "صوتي" : "يدوي"
            lines.append([
                esc(dateStr),
                esc(typeAr),
                amountStr,
                esc(tx.currency),
                esc(catName),
                esc(tx.description),
                esc(merchant),
                esc(sourceAr)
            ].joined(separator: ","))
        }
        return bom + lines.joined(separator: "\n")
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
        let (rawDrafts, needsClarification, question) = IraqiArabicFinancialParser.extractDrafts(
            from: transcript,
            defaultCurrency: account.settings.defaultCurrency,
            categories: account.categories,
            memories: account.memories
        )
        let drafts = ensureNonEmptyDrafts(rawDrafts, transcript: transcript, account: account)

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
        let combined = "\(old.transcript) \(clarification.trimmingCharacters(in: .whitespacesAndNewlines))"
        let (rawDrafts, needsClarification, question) = IraqiArabicFinancialParser.extractDrafts(
            from: combined,
            defaultCurrency: db.accounts[idx].settings.defaultCurrency,
            categories: db.accounts[idx].categories,
            memories: db.accounts[idx].memories
        )
        let drafts = ensureNonEmptyDrafts(rawDrafts, transcript: combined, account: db.accounts[idx])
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
                if (changedCategory || item.merchantName != nil) && key.count >= 2 && key != "مصروف عام" && key != "إيراد عام" {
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

    func fetchExtractionContext() throws -> (defaultCurrency: String, categories: [Category], memories: [FinancialMemory]) {
        let idx = try activeAccountIndex()
        let acc = db.accounts[idx]
        return (acc.settings.defaultCurrency, acc.categories, acc.memories)
    }

    func storeExternalVoiceSession(
        transcript: String,
        drafts: [VoiceDraftTransaction],
        needsClarification: Bool,
        clarificationQuestion: String?,
        durationSeconds: Double?
    ) throws -> VoiceSession {
        let idx = try activeAccountIndex()
        let safeDrafts = ensureNonEmptyDrafts(drafts, transcript: transcript, account: db.accounts[idx])
        let session = VoiceSession(
            id: UUID().uuidString,
            transcript: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            languageDetected: "ar",
            drafts: safeDrafts,
            needsClarification: needsClarification,
            clarificationQuestion: clarificationQuestion,
            status: needsClarification ? "needs_clarification" : "pending_review",
            durationSeconds: durationSeconds,
            createdAt: DateHelpers.toISOString(Date()),
            confirmedAt: nil
        )
        db.accounts[idx].voiceSessions.insert(session, at: 0)
        saveToDisk()
        return session
    }

    func fetchVoiceSessionTranscript(sessionId: String) throws -> String {
        let idx = try activeAccountIndex()
        guard let session = db.accounts[idx].voiceSessions.first(where: { $0.id == sessionId }) else {
            throw APIError.serverError(statusCode: 404, code: "NOT_FOUND", message: "الجلسة الصوتية غير موجودة")
        }
        return session.transcript
    }

    func updateExternalVoiceSession(
        sessionId: String,
        transcript: String,
        drafts: [VoiceDraftTransaction],
        needsClarification: Bool,
        clarificationQuestion: String?
    ) throws -> VoiceSession {
        let idx = try activeAccountIndex()
        guard let sIdx = db.accounts[idx].voiceSessions.firstIndex(where: { $0.id == sessionId }) else {
            throw APIError.serverError(statusCode: 404, code: "NOT_FOUND", message: "الجلسة الصوتية غير موجودة")
        }
        let old = db.accounts[idx].voiceSessions[sIdx]
        let safeDrafts = ensureNonEmptyDrafts(drafts, transcript: transcript, account: db.accounts[idx])
        let updated = VoiceSession(
            id: old.id,
            transcript: transcript,
            languageDetected: "ar",
            drafts: safeDrafts,
            needsClarification: needsClarification,
            clarificationQuestion: clarificationQuestion,
            status: needsClarification ? "needs_clarification" : "pending_review",
            durationSeconds: old.durationSeconds,
            createdAt: old.createdAt,
            confirmedAt: nil
        )
        db.accounts[idx].voiceSessions[sIdx] = updated
        saveToDisk()
        return updated
    }

    private func ensureNonEmptyDrafts(
        _ drafts: [VoiceDraftTransaction],
        transcript: String,
        account: StoredAccount
    ) -> [VoiceDraftTransaction] {
        if !drafts.isEmpty { return drafts }
        let defaultCat = account.categories.first(where: { $0.type == .expense }) ?? account.categories.first
        return [
            VoiceDraftTransaction(
                tempId: "fallback-\(UUID().uuidString.prefix(6))",
                type: .expense,
                amount: nil,
                currency: account.settings.defaultCurrency,
                categoryId: defaultCat?.id,
                categoryName: defaultCat?.nameAr ?? "مصروفات أخرى",
                description: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
                merchantName: nil,
                transactionDate: DateHelpers.toISOString(Date()),
                confidence: 0.6,
                matchedMemoryId: nil
            )
        ]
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

    // MARK: - Smart Assistant (100% Real On-Device Programmatic Data + Iraqi Q&A)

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
            replyText = buildAnswer(
                question: text,
                account: account,
                metrics: metrics,
                topCategories: Self.breakdown(transactions: account.transactions.filter { $0.type == .expense })
            )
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

    func prepareOpenAIAssistantContext(question: String) throws -> (
        metrics: AssistantComputedMetrics,
        topCategories: [CategoryBreakdownItem],
        recentHistory: [AssistantMessage],
        learnedMemoryReply: String?
    ) {
        let idx = try activeAccountIndex()
        let account = db.accounts[idx]
        let metrics = computeMetrics(for: account, question: question)
        let topCats = Self.breakdown(transactions: account.transactions.filter { $0.type == .expense })
        let learned = tryLearnMemory(accountIndex: idx, message: question)
        return (metrics, topCats, Array(account.messages.suffix(8)), learned)
    }

    func saveExternalAssistantExchange(
        question: String,
        reply: String,
        metrics: AssistantComputedMetrics,
        modelName: String
    ) throws -> SendAssistantMessageResponse {
        let idx = try activeAccountIndex()
        let now = DateHelpers.toISOString(Date())
        let userMsg = AssistantMessage(id: UUID().uuidString, role: "user", content: question, computedMetrics: nil, createdAt: now)
        let assistantMsg = AssistantMessage(
            id: UUID().uuidString,
            role: "assistant",
            content: reply,
            computedMetrics: metrics,
            createdAt: DateHelpers.toISOString(Date())
        )
        db.accounts[idx].messages.append(userMsg)
        db.accounts[idx].messages.append(assistantMsg)
        saveToDisk()
        return SendAssistantMessageResponse(userMessage: userMsg, assistantMessage: assistantMsg, usedAIModel: modelName)
    }

    private func tryLearnMemory(accountIndex idx: Int, message: String) -> String? {
        let pattern = #"(?:تذكر\s+(?:ان|أن)\s+|خلي\s+|صنف\s+)?(?:كلمة\s+)?[«"']?(.+?)[»"']?\s+(?:يصنف|تصنف|تتبع|يتبع|يندرج|تندرج|صنفه|صنفها)?\s*(?:ضمن|تحت|في\s+تصنيف|بتصنيف|بـ)\s*[«"']?(.+?)[»"']?[.!؟]?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: message, range: NSRange(message.startIndex..., in: message)),
              let phraseRange = Range(match.range(at: 1), in: message),
              let catRange = Range(match.range(at: 2), in: message) else {
            return nil
        }

        let phrase = String(message[phraseRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        let targetCat = String(message[catRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard phrase.count >= 2, targetCat.count >= 2 else { return nil }

        let normTarget = IraqiArabicFinancialParser.normalize(targetCat)
        let matchedCat = db.accounts[idx].categories.first {
            IraqiArabicFinancialParser.normalize($0.nameAr).contains(normTarget) || normTarget.contains(IraqiArabicFinancialParser.normalize($0.nameAr))
        } ?? db.accounts[idx].categories.first

        guard let cat = matchedCat else { return nil }
        _ = try? saveMemory(phrase: phrase, category: cat, memoryType: "merchant_category")
        return "تم الحفظ في ذاكرتك المالية. من الآن فصاعداً سأصنّف «\(phrase)» تلقائياً ضمن «\(cat.nameAr)»."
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

        let normQ = IraqiArabicFinancialParser.normalize(question)
        let stopwords: Set<String> = ["مصروفات", "ايرادات", "اخري", "والمواصلات", "والطعام"]
        var matchedCatQuery: AssistantMatchedCategory? = nil

        for cat in account.categories {
            let tokens = IraqiArabicFinancialParser.normalize(cat.nameAr)
                .split(separator: " ")
                .map { String($0) }
                .filter { $0.count >= 3 && !stopwords.contains($0) }
            let hit = normQ.contains(IraqiArabicFinancialParser.normalize(cat.nameAr)) || tokens.contains { tok in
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

    private func buildAnswer(
        question: String,
        account: StoredAccount,
        metrics: AssistantComputedMetrics,
        topCategories: [CategoryBreakdownItem]
    ) -> String {
        let norm = IraqiArabicFinancialParser.normalize(question)
        let numFmt = account.settings.displayNumberFormat
        let fmt: (Double) -> String = { CurrencyFormatter.format($0, currency: metrics.currency, numberFormat: numFmt) }
        let cal = Calendar.current

        if let cat = metrics.matchedCategoryQuery {
            if norm.contains("اسبوع") {
                return "صرفت على «\(cat.categoryNameAr)» خلال هذا الأسبوع \(fmt(cat.thisWeekExpense))."
            }
            return "مصروفاتك على «\(cat.categoryNameAr)» هذا الشهر: \(fmt(cat.thisMonthExpense)) (\(cat.transactionCountThisMonth) عمليات)، والإجمالي الكلي: \(fmt(cat.allTimeExpense))."
        }

        if norm.contains("اليوم") {
            let todayTxs = account.transactions.filter { cal.isDateInToday($0.parsedDate) }
            let todayExp = todayTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
            let todayInc = todayTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
            return "اليوم صرفت \(fmt(todayExp)) واستلمت \(fmt(todayInc)) (إجمالي \(todayTxs.count) عمليات)."
        }

        if norm.contains("امس") || norm.contains("البارحه") {
            let yTxs = account.transactions.filter { cal.isDateInYesterday($0.parsedDate) }
            let yExp = yTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
            return "يوم أمس صرفت \(fmt(yExp)) (من أصل \(yTxs.count) عمليات)."
        }

        if norm.contains("قارن") || norm.contains("الشهر الماضي") || norm.contains("الشهر الفات") {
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

        if norm.contains("ايراد") || norm.contains("راتب") || norm.contains("دخل") || norm.contains("استلمت") {
            return "مجموع إيراداتك الكلي: \(fmt(metrics.allTime.totalIncome))، منها \(fmt(metrics.thisMonth.income)) خلال هذا الشهر."
        }

        if norm.contains("رصيد") || norm.contains("عندي") || norm.contains("باقي") {
            return "رصيدك الصافي الحالي هو \(fmt(metrics.allTime.balance)) (إيرادات \(fmt(metrics.allTime.totalIncome)) − مصروفات \(fmt(metrics.allTime.totalExpense)))."
        }

        if norm.contains("اسبوع") {
            return "صرفت خلال آخر 7 أيام مبلغ \(fmt(metrics.thisWeek.expense)) (من أصل \(metrics.thisWeek.transactionCount) عمليات)."
        }

        if norm.contains("هذا الشهر") || norm.contains("الشهر") {
            return "خلال هذا الشهر صرفت \(fmt(metrics.thisMonth.expense)) واستلمت \(fmt(metrics.thisMonth.income)) (\(metrics.thisMonth.transactionCount) عمليات)."
        }

        return "ملخصك المالي الحقيقي:\n• إجمالي الإيرادات: \(fmt(metrics.allTime.totalIncome))\n• إجمالي المصروفات: \(fmt(metrics.allTime.totalExpense))\n• الرصيد الصافي: \(fmt(metrics.allTime.balance))\n• مصروفات هذا الشهر: \(fmt(metrics.thisMonth.expense))"
    }

    private static func normalizeArabicPhrase(_ text: String) -> String {
        IraqiArabicFinancialParser.normalize(text)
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
