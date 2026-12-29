import Foundation

struct OpenAIExtractionResult {
    let drafts: [VoiceDraftTransaction]
    let needsClarification: Bool
    let clarificationQuestion: String?
}

/// Direct OpenAI API integration (Whisper Speech-to-Text + GPT-4o-mini / GPT-4o).
/// Security: API key is NEVER hardcoded — read exclusively from Apple Keychain via `KeychainManager`.
final class DirectOpenAIService {
    static let shared = DirectOpenAIService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 45
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    var isConfigured: Bool {
        KeychainManager.shared.getOpenAIKey() != nil
    }

    var activeModelName: String {
        AppPreferences.openAIModel
    }

    /// Whether Whisper should be used for audio transcription
    var shouldUseWhisper: Bool {
        guard isConfigured else { return false }
        let pref = AppPreferences.speechEngine
        return pref == "auto" || pref == "openai_whisper"
    }

    // MARK: - Key Verification

    func verifyAPIKey(_ rawKey: String) async throws -> Bool {
        let apiKey = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard apiKey.hasPrefix("sk-"), apiKey.count >= 20 else {
            throw APIError.serverError(
                statusCode: 400,
                code: "INVALID_KEY_FORMAT",
                message: "صيغة المفتاح غير صحيحة — يجب أن يبدأ بـ sk-"
            )
        }

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/models")!)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkFailure("تعذر الاتصال بخادم OpenAI")
        }

        if (200...299).contains(http.statusCode) {
            return true
        }

        if http.statusCode == 401 {
            throw APIError.unauthorized("مفتاح OpenAI غير صالح أو منتهي الصلاحية. أنشئ مفتاحاً جديداً من platform.openai.com.")
        }

        let serverMsg = extractOpenAIErrorMessage(from: data) ?? "فشل التحقق من المفتاح (HTTP \(http.statusCode))"
        throw APIError.serverError(statusCode: http.statusCode, code: "OPENAI_ERROR", message: serverMsg)
    }

    // MARK: - Whisper Speech-to-Text (Iraqi + MSA Arabic)

    func transcribeAudio(fileURL: URL) async throws -> String {
        guard let apiKey = KeychainManager.shared.getOpenAIKey() else {
            throw APIError.unauthorized("يرجى إضافة مفتاح OpenAI من الإعدادات أولاً")
        }

        let audioData = try Data(contentsOf: fileURL)
        guard !audioData.isEmpty else {
            throw APIError.serverError(statusCode: 400, code: "EMPTY_AUDIO", message: "ملف الصوت فارغ")
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 35
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func appendField(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }

        appendField("model", "whisper-1")
        appendField("language", "ar")
        appendField(
            "prompt",
            "لهجة عراقية وعربية فصحى لتسجيل مصروفات وإيرادات بالدينار العراقي والدولار: صرفت 25 ألف للبنزين، اشتريت غداء بعشرة آلاف دينار، استلمت راتبي مليون ونصف، اشتريت ملابس بـ 75 ألف، ورقة، نص ورقة، كافيه، مطعم."
        )

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"voice.m4a\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/m4a\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkFailure("تعذر الاتصال بخدمة تحويل الصوت OpenAI Whisper")
        }

        guard (200...299).contains(http.statusCode) else {
            let msg = extractOpenAIErrorMessage(from: data) ?? "خطأ في خدمة الصوت (HTTP \(http.statusCode))"
            throw APIError.serverError(statusCode: http.statusCode, code: "WHISPER_ERROR", message: msg)
        }

        struct WhisperResponse: Decodable {
            let text: String
        }

        let decoded = try JSONDecoder().decode(WhisperResponse.self, from: data)
        let text = decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw APIError.serverError(statusCode: 400, code: "EMPTY_TRANSCRIPT", message: "لم يتم التقاط كلام واضح، حاول التحدث بصوت أوضح.")
        }
        return text
    }

    // MARK: - Structured Financial Transaction Extraction (GPT-4o-mini / GPT-4o)

    func extractTransactions(
        transcript: String,
        defaultCurrency: String,
        categories: [Category],
        memories: [FinancialMemory]
    ) async throws -> OpenAIExtractionResult {
        guard let apiKey = KeychainManager.shared.getOpenAIKey() else {
            throw APIError.unauthorized("مفتاح OpenAI غير مضاف")
        }

        let todayISO = DateHelpers.toISOString(Date())
        let categoriesList = categories.map { "- \($0.nameAr) (\($0.type.rawValue))" }.joined(separator: "\n")
        let memoriesList = memories.prefix(25).map { mem in
            "- «\(mem.keyPhrase)» -> \(mem.valueJson.categoryName ?? "") (\(mem.valueJson.type ?? "expense"))"
        }.joined(separator: "\n")

        let systemPrompt = """
        أنت محلل مالي ذكي لتطبيق MoneyMind AI مخصص للهجة العراقية والعربية الفصحى.
        مهمتك استخراج العمليات المالية من كلام المستخدم بدقة عالية جداً وإرجاع JSON فقط بدون أي نص خارج JSON.

        قواعد صارمة:
        1. لا تختلق أي مبلغ أو عملية غير موجودة في الكلام.
        2. فهم الأرقام العراقية والعربية بدقة:
           - "25 ألف" أو "٢٥ الف" أو "خمسة وعشرين ألف" = 25000
           - "عشرة آلاف" أو "10 آلاف" = 10000
           - "مليون ونصف" أو "مليون ونص" = 1500000
           - "ربع مليون" = 250000، "نص مليون" = 500000
           - "ورقة" = 100 دولار (USD)، "نص ورقة" = 50 USD، "ورقتين" = 200 USD، "شدة" = 10000 USD
           - إذا قال "25,000" فهي 25000 (عملية واحدة وليست عمليتين!).
        3. الوصف (description): يجب أن يكون مختصراً ونظيفاً يعبر عن الشيء المشترى أو مصدر الدخل فقط (مثلاً: "بنزين"، "غداء"، "راتب"، "ملابس") بدون تكرار الأرقام أو كلمة "ألف" أو "صرفت".
        4. يمكن استخراج عدة عمليات من جملة واحدة إذا ذكر المستخدم أكثر من عملية.
        5. إذا لم يذكر المستخدم مبلغاً واضحاً، ضع amount = null و needsClarification = true واكتب سؤالاً لطيفاً باللهجة العربية في clarificationQuestion.
        6. التزم بتصنيفات المستخدم المتاحة والذاكرة المالية الخاصة به.
        7. التاريخ الحالي بصيغة ISO8601 هو: \(todayISO) (إذا قال "أمس" أو "البارحة" انقص يوماً، وإلا استخدم التاريخ الحالي).
        8. العملة الافتراضية للمستخدم: \(defaultCurrency) (استخدم USD فقط إذا ذكر دولار/ورقة/شدة).

        التصنيفات المتاحة:
        \(categoriesList)

        الذاكرة المالية للمستخدم:
        \(memoriesList.isEmpty ? "لا توجد ذكريات محفوظة بعد." : memoriesList)

        أرجع JSON بهذه البنية الدقيقة:
        {
          "needsClarification": false,
          "clarificationQuestion": null,
          "drafts": [
            {
              "type": "expense" | "income",
              "amount": 25000,
              "currency": "\(defaultCurrency)",
              "categoryName": "اسم التصنيف من القائمة أعلاه",
              "description": "وصف قصير نظيف",
              "merchantName": "اسم المحل أو المكان إن وُجد وإلا null",
              "transactionDate": "\(todayISO)",
              "confidence": 0.95
            }
          ]
        }
        """

        let payload: [String: Any] = [
            "model": activeModelName,
            "temperature": 0.1,
            "response_format": ["type": "json_object"],
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": transcript]
            ]
        ]

        let rawJSON = try await callChatCompletions(apiKey: apiKey, payload: payload)

        struct RawDraft: Decodable {
            let type: String?
            let amount: Double?
            let currency: String?
            let categoryName: String?
            let description: String?
            let merchantName: String?
            let transactionDate: String?
            let confidence: Double?
        }

        struct RawExtraction: Decodable {
            let needsClarification: Bool?
            let clarificationQuestion: String?
            let drafts: [RawDraft]?
        }

        guard let jsonData = rawJSON.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(RawExtraction.self, from: jsonData) else {
            throw APIError.decodingFailure("تعذر قراءة استجابة الذكاء الاصطناعي")
        }

        let mappedDrafts: [VoiceDraftTransaction] = (parsed.drafts ?? []).enumerated().map { idx, item in
            let txType: TransactionType = (item.type?.lowercased() == "income") ? .income : .expense
            let matchedCat = matchCategory(name: item.categoryName, type: txType, categories: categories)
            let currency = (item.currency?.uppercased().isEmpty == false) ? item.currency!.uppercased() : defaultCurrency
            let cleanDesc = (item.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let finalDesc = cleanDesc.isEmpty ? (matchedCat?.nameAr ?? (txType == .income ? "إيراد عام" : "مصروف عام")) : cleanDesc
            let dateStr = (item.transactionDate?.isEmpty == false) ? item.transactionDate! : todayISO

            return VoiceDraftTransaction(
                tempId: "ai-\(idx + 1)-\(UUID().uuidString.prefix(5))",
                type: txType,
                amount: (item.amount ?? 0) > 0 ? item.amount : nil,
                currency: currency,
                categoryId: matchedCat?.id,
                categoryName: matchedCat?.nameAr ?? item.categoryName ?? (txType == .income ? "إيرادات أخرى" : "مصروفات أخرى"),
                description: finalDesc,
                merchantName: (item.merchantName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? item.merchantName : nil,
                transactionDate: dateStr,
                confidence: item.confidence ?? 0.92,
                matchedMemoryId: nil
            )
        }

        let anyMissingAmount = mappedDrafts.isEmpty || mappedDrafts.contains { ($0.amount ?? 0) <= 0 }
        let needsClarification = (parsed.needsClarification ?? false) || anyMissingAmount
        let question = parsed.clarificationQuestion ?? (anyMissingAmount ? "لم ألتقط المبلغ بوضوح، يمكنك إدخال المبلغ وتعديل العملية مباشرة بالأسفل." : nil)

        return OpenAIExtractionResult(
            drafts: mappedDrafts,
            needsClarification: needsClarification,
            clarificationQuestion: question
        )
    }

    // MARK: - AI Financial Assistant (Strictly Grounded in Computed Metrics)

    func generateAssistantReply(
        question: String,
        metrics: AssistantComputedMetrics,
        topCategories: [CategoryBreakdownItem],
        recentHistory: [AssistantMessage]
    ) async throws -> String {
        guard let apiKey = KeychainManager.shared.getOpenAIKey() else {
            throw APIError.unauthorized("مفتاح OpenAI غير مضاف")
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        let metricsJSON = (try? encoder.encode(metrics)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let topCatsSummary = topCategories.prefix(6).map {
            "- \($0.categoryNameAr): \(Int($0.totalAmount)) \(metrics.currency) (\(String(format: "%.1f", $0.percentage))%)"
        }.joined(separator: "\n")

        let systemPrompt = """
        أنت المساعد المالي الذكي لتطبيق MoneyMind AI. تتحدث باللغة العربية الواضحة والودية وتفهم اللهجة العراقية ممتازاً.
        قواعد صارمة جداً:
        - اعتمد فقط على الأرقام الحقيقية المحسوبة برمجياً أدناه، ولا تخترع أو تخمن أي رقم أبداً.
        - إذا كانت البيانات فارغة (0)، أخبر المستخدم بوضوح ولطف أنه لم يسجل عمليات بعد.
        - اجعل إجابتك دقيقة، مختصرة، منظمة بنقاط عند الحاجة، وقدم نصيحة مالية عملية قصيرة إن كان ذلك مفيداً.

        البيانات المالية الحقيقية للمستخدم (محسوبة برمجياً):
        \(metricsJSON)

        أعلى التصنيفات إنفاقاً:
        \(topCatsSummary.isEmpty ? "لا توجد مصروفات مسجلة بعد." : topCatsSummary)
        """

        var messages: [[String: String]] = [["role": "system", "content": systemPrompt]]
        for msg in recentHistory.suffix(6) {
            let role = (msg.role == "assistant") ? "assistant" : "user"
            messages.append(["role": role, "content": msg.content])
        }
        messages.append(["role": "user", "content": question])

        let payload: [String: Any] = [
            "model": activeModelName,
            "temperature": 0.3,
            "messages": messages
        ]

        return try await callChatCompletions(apiKey: apiKey, payload: payload)
    }

    // MARK: - Private Networking Helpers

    private func callChatCompletions(apiKey: String, payload: [String: Any]) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkFailure("تعذر الاتصال بخادم OpenAI")
        }

        guard (200...299).contains(http.statusCode) else {
            let msg = extractOpenAIErrorMessage(from: data) ?? "خطأ من OpenAI (HTTP \(http.statusCode))"
            throw APIError.serverError(statusCode: http.statusCode, code: "OPENAI_CHAT_ERROR", message: msg)
        }

        struct ChatResponse: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable {
                    let content: String?
                }
                let message: Message
            }
            let choices: [Choice]
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content?.trimmingCharacters(in: .whitespacesAndNewlines),
              !content.isEmpty else {
            throw APIError.decodingFailure("استجابة فارغة من OpenAI")
        }
        return content
    }

    private func matchCategory(name: String?, type: TransactionType, categories: [Category]) -> Category? {
        let sameType = categories.filter { $0.type == type }
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let norm = IraqiArabicFinancialParser.normalize(name)
            if let exact = sameType.first(where: { IraqiArabicFinancialParser.normalize($0.nameAr) == norm }) {
                return exact
            }
            if let partial = sameType.first(where: {
                let cNorm = IraqiArabicFinancialParser.normalize($0.nameAr)
                return cNorm.contains(norm) || norm.contains(cNorm)
            }) {
                return partial
            }
            if let anyMatch = categories.first(where: {
                let cNorm = IraqiArabicFinancialParser.normalize($0.nameAr)
                return cNorm.contains(norm) || norm.contains(cNorm)
            }) {
                return anyMatch
            }
        }
        return sameType.first(where: { $0.nameAr.contains("أخرى") }) ?? sameType.first ?? categories.first
    }

    private func extractOpenAIErrorMessage(from data: Data) -> String? {
        struct ErrorEnvelope: Decodable {
            struct Inner: Decodable { let message: String? }
            let error: Inner?
        }
        return (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error?.message
    }
}
