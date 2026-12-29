import Foundation

/// Direct OpenAI API integration (Whisper Speech-to-Text + GPT-4o-mini) for local personal testing.
/// Security: NEVER hardcodes any API key — reads ONLY the key the user saves into their device's Keychain.
final class DirectOpenAIService {
    static let shared = DirectOpenAIService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    var isConfigured: Bool {
        KeychainManager.shared.getOpenAIKey() != nil
    }

    private func requireKey() throws -> String {
        guard let key = KeychainManager.shared.getOpenAIKey() else {
            throw APIError.unauthorized("يرجى إدخال مفتاح OpenAI في الإعدادات أولاً")
        }
        return key
    }

    // MARK: - Verify API Key

    func verifyAPIKey(_ candidateKey: String) async -> (ok: Bool, message: String) {
        let key = candidateKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard key.hasPrefix("sk-") else {
            return (false, "صيغة المفتاح غير صحيحة (يجب أن يبدأ بـ sk-)")
        }
        guard let url = URL(string: "https://api.openai.com/v1/models/gpt-4o-mini") else {
            return (false, "رابط غير صالح")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return (false, "استجابة غير صالحة من OpenAI")
            }
            if (200...299).contains(http.statusCode) {
                return (true, "تم التحقق من المفتاح بنجاح • OpenAI GPT-4o-mini + Whisper جاهز ✓")
            }
            if let errMsg = extractOpenAIErrorMessage(from: data) {
                return (false, "خطأ من OpenAI (\(http.statusCode)): \(errMsg)")
            }
            return (false, "فشل التحقق من المفتاح (رمز \(http.statusCode))")
        } catch {
            return (false, "تعذر الاتصال بـ OpenAI: \(error.localizedDescription)")
        }
    }

    // MARK: - Speech-to-Text (OpenAI Whisper)

    func transcribeAudio(fileURL: URL) async throws -> String {
        let apiKey = try requireKey()
        guard let url = URL(string: "https://api.openai.com/v1/audio/transcriptions") else {
            throw APIError.invalidURL
        }

        let boundary = "OpenAI-\(UUID().uuidString)"
        let audioData = try Data(contentsOf: fileURL)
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
            "تسجيل صوتي مالي باللهجة العراقية والعربية الفصحى. أمثلة: صرفت 25 ألف، اشتريت غداء بعشرة آلاف دينار، دفعت 25 ألف للبنزين، استلمت راتبي مليون ونصف، اشتريت ملابس بـ 75 ألف، استلمت 50 ألف من العمل، مطعم أبو علي، ورقة دولار، دينار عراقي."
        )

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileURL.lastPathComponent)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/mp4\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkFailure("استجابة غير صالحة من OpenAI")
        }
        guard (200...299).contains(http.statusCode) else {
            let msg = extractOpenAIErrorMessage(from: data) ?? "رمز الخطأ \(http.statusCode)"
            throw APIError.serverError(statusCode: http.statusCode, code: "OPENAI_STT_ERROR", message: "خطأ في تحويل الصوت عبر OpenAI: \(msg)")
        }

        struct WhisperResponse: Decodable { let text: String }
        let decoded = try JSONDecoder().decode(WhisperResponse.self, from: data)
        let text = decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw APIError.serverError(statusCode: 422, code: "EMPTY_AUDIO", message: "لم يتم سماع كلام واضح، حاول التحدث بصوت أوضح.")
        }
        return text
    }

    // MARK: - Multi-Transaction Iraqi Arabic Extraction (GPT-4o-mini)

    private struct ExtractionResultJSON: Decodable {
        struct TxItem: Decodable {
            let type: String
            let amount: Double?
            let currency: String?
            let categoryName: String
            let description: String
            let merchantName: String?
            let transactionDate: String?
            let confidence: Double?
        }
        let transactions: [TxItem]
        let needsClarification: Bool
        let clarificationQuestion: String?
    }

    func extractTransactions(
        transcript: String,
        defaultCurrency: String,
        categories: [Category],
        memories: [FinancialMemory]
    ) async throws -> (drafts: [VoiceDraftTransaction], needsClarification: Bool, clarificationQuestion: String?) {
        let nowIso = DateHelpers.toISOString(Date())
        let categoriesText = categories.map { "- \($0.nameAr) (\($0.type == .income ? "إيراد" : "مصروف"))" }.joined(separator: "\n")
        let memoriesText = memories.isEmpty
            ? "لا توجد تفضيلات محفوظة بعد."
            : memories.prefix(30).map { "- \"\($0.keyPhrase)\" => \($0.valueJson.categoryName ?? "") (\($0.valueJson.type ?? "expense"))" }.joined(separator: "\n")

        let systemPrompt = """
        أنت محرك ذكاء اصطناعي مالي فائق الدقة لتطبيق MoneyMind AI، خبير باللهجة العراقية والعربية الفصحى.
        التاريخ الحالي (ISO-8601): \(nowIso)
        العملة الافتراضية للمستخدم: \(defaultCurrency)

        التصنيفات المتاحة:
        \(categoriesText)

        الذاكرة المالية الخاصة بالمستخدم (التزم بها أولاً عند تطابق اسم المتجر أو المكان):
        \(memoriesText)

        قواعد صارمة جداً:
        1. افهم الأرقام والتعابير العراقية بدقة تامة:
           - "25 الف" / "٢٥ ألف" = 25000 (IQD)
           - "عشرة آلاف" = 10000، "75 ألف" = 75000، "مليون ونص" = 1500000، "ربع مليون" = 250000، "نص مليون" = 500000، "25 ألف ونص" = 25500
           - "ورقة" = 100 (USD)، "ورقتين" = 200 (USD)، "نص ورقة" = 50 (USD)
        2. استخرج كل العمليات المذكورة (قد يذكر المستخدم أكثر من عملية في نفس الجملة).
        3. اكتب description قصيراً وواضحاً ونظيفاً بالعربية يعبّر عن سبب المصروف أو الإيراد فقط (مثلاً: "غداء"، "بنزين"، "ملابس"، "راتب شهري"، وإذا لم يذكر المستخدم السبب مثل "صرفت 25 ألف" فاكتب "مصروف عام" — لا تكتب أبداً كلمة "ألف" أو الأرقام في الوصف!).
        4. لا تختلق أي عملية غير مذكورة. إذا كان المبلغ غير واضح أو غير مذكور ضع amount = null و needsClarification = true واكتب سؤالاً لطيفاً بالعربية في clarificationQuestion.
        5. اختر categoryName مطابقاً تماماً لأحد التصنيفات المتاحة أعلاه.
        6. أعد JSON فقط بهذا الشكل:
        {
          "transactions": [
            {
              "type": "expense" | "income",
              "amount": number | null,
              "currency": "IQD" | "USD" | ...,
              "categoryName": "اسم التصنيف",
              "description": "وصف قصير ونظيف",
              "merchantName": "اسم المتجر إن وجد وإلا null",
              "transactionDate": "ISO-8601",
              "confidence": 0.95
            }
          ],
          "needsClarification": false,
          "clarificationQuestion": null
        }
        """

        let rawJSON = try await chatCompletion(
            systemPrompt: systemPrompt,
            messages: [["role": "user", "content": transcript]],
            jsonMode: true,
            temperature: 0.1
        )

        guard let data = rawJSON.data(using: .utf8) else {
            throw APIError.decodingFailure("فشل قراءة رد OpenAI")
        }
        let parsed = try JSONDecoder().decode(ExtractionResultJSON.self, from: data)

        var drafts: [VoiceDraftTransaction] = []
        for (i, item) in parsed.transactions.enumerated() {
            let txType: TransactionType = item.type.lowercased() == "income" ? .income : .expense
            let matchedCat = matchCategory(name: item.categoryName, type: txType, in: categories)
            let matchedMem = memories.first { mem in
                let key = mem.keyPhrase.lowercased()
                return key.count >= 2 && (
                    transcript.lowercased().contains(key) ||
                    (item.merchantName?.lowercased().contains(key) == true)
                )
            }

            drafts.append(VoiceDraftTransaction(
                tempId: "draft-\(i + 1)",
                type: txType,
                amount: item.amount,
                currency: (item.currency ?? defaultCurrency).uppercased(),
                categoryId: matchedCat?.id,
                categoryName: matchedCat?.nameAr ?? item.categoryName,
                description: item.description.trimmingCharacters(in: .whitespacesAndNewlines),
                merchantName: item.merchantName,
                transactionDate: item.transactionDate ?? nowIso,
                confidence: item.confidence ?? 0.95,
                matchedMemoryId: matchedMem?.id
            ))
        }

        let hasMissing = drafts.contains { $0.amount == nil }
        let needsClarification = parsed.needsClarification || hasMissing || drafts.isEmpty
        let question = parsed.clarificationQuestion ?? (hasMissing ? "المبلغ غير واضح في إحدى العمليات، كم كان المبلغ بالضبط؟" : nil)
        return (drafts, needsClarification, question)
    }

    // MARK: - Real-Data AI Assistant Reply (GPT-4o-mini)

    func generateAssistantReply(
        question: String,
        metrics: AssistantComputedMetrics,
        topCategories: [CategoryBreakdownItem],
        recentHistory: [AssistantMessage]
    ) async throws -> String {
        struct MetricsContext: Encodable {
            let metrics: AssistantComputedMetrics
            let topSpendingCategories: [CategoryBreakdownItem]
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        let metricsJSON = (try? String(data: encoder.encode(MetricsContext(metrics: metrics, topSpendingCategories: topCategories)), encoding: .utf8)) ?? "{}"

        let systemPrompt = """
        أنت المساعد المالي الذكي لتطبيق MoneyMind AI، تتحدث بالعربية الودودة وتفهم اللهجة العراقية بطلاقة.
        قاعدة ذهبية: جميع الأرقام أدناه محسوبة برمجياً بدقة 100% من بيانات المستخدم الحقيقية.
        ممنوع تماماً تخمين أو اختلاق أي رقم — اعتمد فقط على هذه البيانات الموثقة:
        \(metricsJSON)

        أجب بوضوح واختصار واذكر العملة (\(metrics.currency))، وقدم نصيحة مالية مختصرة ومفيدة إذا كانت مناسبة.
        """

        var messages: [[String: String]] = recentHistory.suffix(6).map {
            ["role": $0.isUser ? "user" : "assistant", "content": $0.content]
        }
        messages.append(["role": "user", "content": question])

        return try await chatCompletion(
            systemPrompt: systemPrompt,
            messages: messages,
            jsonMode: false,
            temperature: 0.25
        )
    }

    // MARK: - HTTP Helper

    private func chatCompletion(
        systemPrompt: String,
        messages: [[String: String]],
        jsonMode: Bool,
        temperature: Double
    ) async throws -> String {
        let apiKey = try requireKey()
        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw APIError.invalidURL
        }

        var allMessages: [[String: String]] = [["role": "system", "content": systemPrompt]]
        allMessages.append(contentsOf: messages)

        var payload: [String: Any] = [
            "model": "gpt-4o-mini",
            "temperature": temperature,
            "messages": allMessages
        ]
        if jsonMode {
            payload["response_format"] = ["type": "json_object"]
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkFailure("استجابة غير صالحة من OpenAI")
        }
        guard (200...299).contains(http.statusCode) else {
            let msg = extractOpenAIErrorMessage(from: data) ?? "رمز الخطأ \(http.statusCode)"
            throw APIError.serverError(statusCode: http.statusCode, code: "OPENAI_CHAT_ERROR", message: "خطأ من OpenAI: \(msg)")
        }

        struct ChatResponse: Decodable {
            struct Choice: Decodable {
                struct Msg: Decodable { let content: String? }
                let message: Msg
            }
            let choices: [Choice]
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content?.trimmingCharacters(in: .whitespacesAndNewlines),
              !content.isEmpty else {
            throw APIError.decodingFailure("رد فارغ من OpenAI")
        }
        return content
    }

    private func matchCategory(name: String, type: TransactionType, in categories: [Category]) -> Category? {
        let sameType = categories.filter { $0.type == type }
        let target = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let exact = sameType.first(where: { $0.nameAr.lowercased() == target || $0.nameEn.lowercased() == target }) {
            return exact
        }
        if let partial = sameType.first(where: { $0.nameAr.lowercased().contains(target) || target.contains($0.nameAr.lowercased()) }) {
            return partial
        }
        return sameType.first(where: { $0.nameAr.contains("أخرى") }) ?? sameType.first
    }

    private func extractOpenAIErrorMessage(from data: Data) -> String? {
        struct OAIError: Decodable {
            struct Inner: Decodable { let message: String? }
            let error: Inner?
        }
        return (try? JSONDecoder().decode(OAIError.self, from: data))?.error?.message
    }
}
