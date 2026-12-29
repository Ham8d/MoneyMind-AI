import Foundation

/// Advanced on-device Iraqi Arabic & Modern Standard Arabic financial NLP engine.
/// Designed specifically to work with Apple Speech-to-Text (`ar-IQ` / `ar-SA`):
/// - Strips invisible Unicode RTL/LTR formatting marks inserted by iOS dictation
/// - Compositionally parses Iraqi spoken & numeric amounts from 250 IQD to 99M IQD & USD "ورقة"
/// - Extracts multiple transactions from a single voice utterance
/// - Understands Iraqi relative dates ("البارحة", "أمس", "قبل يومين")
/// - Produces clean Arabic descriptions (never leaves "ألف" or raw numbers in description)
enum IraqiArabicFinancialParser {

    struct ParsedAmount {
        let amount: Double
        let currencyOverride: String?
    }

    // MARK: - Normalization

    static func normalize(_ text: String) -> String {
        let stripped = text
            .replacingOccurrences(of: #"[\u200B-\u200F\u202A-\u202E\u2066-\u2069\u061C\uFEFF\u0640\u064B-\u065F\u0670]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "\u{00A0}", with: " ")
        let western = ArabicNumberConverter.toWesternDigits(stripped).lowercased()
        return western
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ؤ", with: "و")
            .replacingOccurrences(of: "ئ", with: "ي")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Main Extraction Entrypoint

    static func extractDrafts(
        from transcript: String,
        defaultCurrency: String,
        categories: [Category],
        memories: [FinancialMemory]
    ) -> (drafts: [VoiceDraftTransaction], needsClarification: Bool, clarificationQuestion: String?) {
        let cleanInput = transcript
            .replacingOccurrences(of: #"[\u200B-\u200F\u202A-\u202E\u2066-\u2069\u061C\uFEFF]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanInput.isEmpty else {
            return ([], true, "لم يتم التقاط كلام واضح، يرجى إعادة المحاولة.")
        }

        let clauses = splitIntoClauses(cleanInput)
        var drafts: [VoiceDraftTransaction] = []
        var missingClauses: [String] = []

        for (index, rawClause) in clauses.enumerated() {
            let norm = normalize(rawClause)
            let txDate = detectRelativeDate(in: norm)
            var txType = detectType(in: norm)
            let parsedAmount = parseAmount(in: norm)

            let currency: String
            if let override = parsedAmount?.currencyOverride {
                currency = override
            } else if matches(#"(دولار|usd|\$)"#, in: norm) {
                currency = "USD"
            } else if matches(#"(يورو|eur|€)"#, in: norm) {
                currency = "EUR"
            } else if matches(#"(ريال|sar)"#, in: norm) {
                currency = "SAR"
            } else if matches(#"(درهم|aed)"#, in: norm) {
                currency = "AED"
            } else if matches(#"(دينار|الف|الاف|الفين|مليون|ملايين|iqd)"#, in: norm) {
                currency = "IQD"
            } else {
                currency = defaultCurrency
            }

            // 1. Check user's personal Financial Memories FIRST
            var matchedCategory: Category?
            var matchedMerchant: String?
            var matchedMemoryId: String?

            for mem in memories {
                let normKey = normalize(mem.keyPhrase)
                if normKey.count >= 2 && norm.contains(normKey) {
                    matchedCategory = categories.first(where: { $0.id == mem.valueJson.categoryId || $0.nameAr == mem.valueJson.categoryName })
                    matchedMerchant = mem.keyPhrase
                    matchedMemoryId = mem.id
                    if mem.valueJson.type == "income" { txType = .income }
                    if mem.valueJson.type == "expense" { txType = .expense }
                    break
                }
            }

            // 2. Match rich Iraqi & MSA category dictionary
            if matchedCategory == nil {
                matchedCategory = detectCategory(in: norm, type: txType, categories: categories)
            }

            if parsedAmount == nil {
                missingClauses.append(rawClause)
            }

            let resolvedCatName = matchedCategory?.nameAr ?? (txType == .income ? "إيرادات أخرى" : "مصروفات أخرى")
            let description = buildCleanDescription(from: rawClause, categoryName: resolvedCatName, type: txType)

            drafts.append(VoiceDraftTransaction(
                tempId: "draft-\(index + 1)",
                type: txType,
                amount: parsedAmount?.amount,
                currency: currency,
                categoryId: matchedCategory?.id,
                categoryName: resolvedCatName,
                description: description,
                merchantName: matchedMerchant,
                transactionDate: DateHelpers.toISOString(txDate),
                confidence: parsedAmount != nil ? 0.92 : 0.4,
                matchedMemoryId: matchedMemoryId
            ))
        }

        let needsClarification = !missingClauses.isEmpty
        let question = needsClarification
            ? "المبلغ غير واضح في: «\(missingClauses.joined(separator: " ، "))». كم كان المبلغ بالضبط؟"
            : nil

        return (drafts, needsClarification, question)
    }

    // MARK: - Clause Splitting

    private static func splitIntoClauses(_ input: String) -> [String] {
        // Protect numeric thousand separators (e.g. "25,000", "1,500,000", "٢٥٬٠٠٠") BEFORE splitting on commas
        var safeInput = ArabicNumberConverter.toWesternDigits(input)
        // Repeat twice to handle 1,500,000 (multiple commas in one number)
        for _ in 0..<3 {
            safeInput = safeInput.replacingOccurrences(of: #"(\d),(\d{3})(?!\d)"#, with: "$1$2", options: .regularExpression)
        }

        // Split on Arabic comma, semicolon, newline, non-numeric ASCII comma, Iraqi connectors,
        // "و" before an action verb, OR "و" before a new numeric amount preceded by a non-number word (e.g. "15 ألف غداء و25 ألف بنزين")
        let verbPattern = #"(?:سجل|سجلي|اضف|أضف|ضيف|اشتريت|شريت|دفعت|صرفت|انطيت|سددت|اخذت|أخذت|كلفني|كلفتني|عبيت|فولت|تغديت|اتغديت|تعشيت|اتعشيت|تريكت|فطرت|شربت|حجزت|استلمت|قبضت|حصلت|اجاني|أجاني|اجتني|أجتني|نزل|حولولي|ربحت)"#
        let pattern = #"(?:\s*[،\n؛;]\s*|(?<!\d)\s*,\s*(?!\d)|\s+(?:وبعدين|وهمين|وهم|وكذلك)\s+|\s+و(?="# + verbPattern + #"(?:\s|$))|(?<!مليون)(?<!ملايين)(?<!الف)(?<!ألف)(?<!الاف)(?<!آلاف)\s+و(?=\s*\d+(?:\.\d+)?\s*(?:الف|ألف|الاف|آلاف|تالاف|مليون|دينار|دولار)))"#

        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return [safeInput]
        }

        let ns = safeInput as NSString
        let allMatches = regex.matches(in: safeInput, range: NSRange(location: 0, length: ns.length))
        var result: [String] = []
        var cursor = 0

        for m in allMatches {
            let chunk = ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if chunk.count > 1 { result.append(chunk) }
            cursor = m.range.location + m.range.length
        }
        let tail = ns.substring(from: cursor).trimmingCharacters(in: .whitespacesAndNewlines)
        if tail.count > 1 { result.append(tail) }

        return result.isEmpty ? [safeInput] : result
    }

    // MARK: - Relative Dates

    private static func detectRelativeDate(in norm: String) -> Date {
        let cal = Calendar.current
        let now = Date()
        if matches(#"(اول امس|قبل يومين)"#, in: norm) {
            return cal.date(byAdding: .day, value: -2, to: now) ?? now
        }
        if matches(#"(امس|البارحه)"#, in: norm) {
            return cal.date(byAdding: .day, value: -1, to: now) ?? now
        }
        if matches(#"قبل اسبوع"#, in: norm) {
            return cal.date(byAdding: .day, value: -7, to: now) ?? now
        }
        if let daysStr = firstGroup(#"قبل\s+(\d+)\s+ايام"#, in: norm), let days = Int(daysStr), days > 0, days <= 60 {
            return cal.date(byAdding: .day, value: -days, to: now) ?? now
        }
        return now
    }

    // MARK: - Type Detection

    private static func detectType(in norm: String) -> TransactionType {
        let incomeRegex = #"(استلمت|راتب|راتبي|معاش|قبضت|حصلت|اجاني|اجتني|انطوني|نزل الراتب|حولولي|دخل|مكافا|ارباح|ربحت|من العمل|من الشغل|ايراد|بعت)"#
        let expenseRegex = #"(صرفت|دفعت|اشتريت|شريت|انطيت|سددت|حولت|كلفني|كلفتني|عبيت|فولت|تغديت|اتغديت|تعشيت|اتعشيت|تريكت|فطرت|حجزت)"#

        let hasIncome = matches(incomeRegex, in: norm)
        let hasExpense = matches(expenseRegex, in: norm)
        if hasIncome && !hasExpense { return .income }
        if hasIncome && matches(#"(راتب|راتبي|استلمت|قبضت|اجاني|اجتني|حولولي|من العمل|من الشغل)"#, in: norm) {
            return .income
        }
        return .expense
    }

    // MARK: - Compositional Iraqi Arabic & Numeric Amount Parser

    static func parseAmount(in norm: String) -> ParsedAmount? {
        // 1. Iraqi USD slang ("شدة" = $10,000, "ورقة" = $100)
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:شدات|شده)"#, in: norm),
           let n = Double(m.replacingOccurrences(of: ",", with: "")), n > 0 {
            return ParsedAmount(amount: n * 10_000, currencyOverride: "USD")
        }
        if matches(#"شدتين"#, in: norm) { return ParsedAmount(amount: 20_000, currencyOverride: "USD") }
        if matches(#"نص[ف]?\s*شده"#, in: norm) { return ParsedAmount(amount: 5_000, currencyOverride: "USD") }
        if matches(#"(?:^|\s|بـ|ب)شده(?:\s|$)"#, in: norm) { return ParsedAmount(amount: 10_000, currencyOverride: "USD") }

        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:اوراق|ورقات|ورقه)\s*و\s*نص[ف]?"#, in: norm),
           let n = Double(m.replacingOccurrences(of: ",", with: "")), n > 0 {
            return ParsedAmount(amount: (n + 0.5) * 100, currencyOverride: "USD")
        }
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:اوراق|ورقات|ورقه)"#, in: norm),
           let n = Double(m.replacingOccurrences(of: ",", with: "")), n > 0 {
            return ParsedAmount(amount: n * 100, currencyOverride: "USD")
        }
        if matches(#"ورقتين\s*و\s*نص[ف]?"#, in: norm) { return ParsedAmount(amount: 250, currencyOverride: "USD") }
        if matches(#"ورقتين"#, in: norm) { return ParsedAmount(amount: 200, currencyOverride: "USD") }
        if matches(#"نص[ف]?\s*ورقه"#, in: norm) { return ParsedAmount(amount: 50, currencyOverride: "USD") }
        if matches(#"ربع\s*ورقه"#, in: norm) { return ParsedAmount(amount: 25, currencyOverride: "USD") }
        if matches(#"(?:^|\s|بـ|ب)ورقه\s*و\s*نص[ف]?"#, in: norm) { return ParsedAmount(amount: 150, currencyOverride: "USD") }
        if matches(#"(?:^|\s|بـ|ب)ورقه(?:\s|$)"#, in: norm) { return ParsedAmount(amount: 100, currencyOverride: "USD") }

        // 2. Numeric + million ("1.5 مليون", "2 مليون ونص", "1 مليون و 250 الف")
        if let m1 = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)\s*و\s*(\d+(?:[.,]\d+)?)\s*(?:الف|الاف|تالاف)"#, in: norm),
           let millions = Double(m1.replacingOccurrences(of: ",", with: "")) {
            let regex = try? NSRegularExpression(pattern: #"(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)\s*و\s*(\d+(?:[.,]\d+)?)\s*(?:الف|الاف|تالاف)"#)
            if let match = regex?.firstMatch(in: norm, range: NSRange(norm.startIndex..., in: norm)),
               match.numberOfRanges > 2,
               let r2 = Range(match.range(at: 2), in: norm),
               let thousands = Double(String(norm[r2]).replacingOccurrences(of: ",", with: "")) {
                return ParsedAmount(amount: millions * 1_000_000 + thousands * 1_000, currencyOverride: nil)
            }
        }
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)\s*و\s*نص[ف]?"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return ParsedAmount(amount: (base + 0.5) * 1_000_000, currencyOverride: nil)
        }
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)\s*و\s*ربع"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return ParsedAmount(amount: (base + 0.25) * 1_000_000, currencyOverride: nil)
        }
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:مليون|ملايين)"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return ParsedAmount(amount: base * 1_000_000, currencyOverride: nil)
        }

        // 3. Numeric + thousand ("25 الف", "25 الف ونص", "25 الف وربع", "10الاف", "5 تالاف", "25k")
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:الف|الاف|الوف|تالاف)\s*و\s*نص[ف]?"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return ParsedAmount(amount: (base + 0.5) * 1_000, currencyOverride: nil)
        }
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:الف|الاف|الوف|تالاف)\s*و\s*ربع"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return ParsedAmount(amount: (base + 0.25) * 1_000, currencyOverride: nil)
        }
        if let m = firstGroup(#"(\d+(?:[.,]\d+)?)\s*(?:الف|الاف|الوف|تالاف|k(?:\s|$))"#, in: norm),
           let base = Double(m.replacingOccurrences(of: ",", with: "")), base > 0 {
            return ParsedAmount(amount: base * 1_000, currencyOverride: nil)
        }

        // 4. Compositional Spoken Arabic/Iraqi Number Engine
        if let spoken = parseSpokenArabicNumber(in: norm), spoken > 0 {
            return ParsedAmount(amount: spoken, currencyOverride: nil)
        }

        // 5. Standalone digits (e.g. "25000", "75,000", "50 دولار", "500 دينار", "بـ 25000.")
        if let m = firstGroup(#"(?:^|\s|بـ|ب)(\d{1,3}(?:,\d{3})+|\d+(?:\.\d+)?)(?=\s|$|[.,،؛!?]|دينار|دولار|ريال|درهم|يورو)"#, in: norm),
           let val = Double(m.replacingOccurrences(of: ",", with: "")), val > 0 {
            return ParsedAmount(amount: val, currencyOverride: nil)
        }

        return nil
    }

    /// Compositionally parses Iraqi Arabic & MSA spoken numbers:
    /// e.g. "خمسة وعشرين الف" -> 25000, "مليون وميتين الف" -> 1200000, "ثلاثمية وخمسين الف" -> 350000
    private static func parseSpokenArabicNumber(in norm: String) -> Double? {
        let rawTokens = norm
            .replacingOccurrences(of: #"[^\p{Arabic}0-9\s]"#, with: " ", options: .regularExpression)
            .split(separator: " ")
            .map { String($0) }

        let numberValues: [String: Double] = [
            "واحد": 1, "احد": 1, "وحده": 1, "اثنين": 2, "اثنان": 2, "ثنتين": 2,
            "ثلاث": 3, "ثلاثه": 3, "تلاث": 3, "تلاثه": 3,
            "اربع": 4, "اربعه": 4,
            "خمس": 5, "خمسه": 5,
            "ست": 6, "سته": 6,
            "سبع": 7, "سبعه": 7,
            "ثمان": 8, "ثماني": 8, "ثمانيه": 8, "تمن": 8, "تمانيه": 8,
            "تسع": 9, "تسعه": 9,
            "عشر": 10, "عشره": 10,
            "احدعش": 11, "دعش": 11, "احداعش": 11,
            "اثنعش": 12, "طناش": 12, "تنعش": 12, "اثناعش": 12,
            "ثلاثطعش": 13, "تلطعش": 13, "ثلتعش": 13,
            "اربعطعش": 14, "اربتعش": 14,
            "خمسطعش": 15, "خمستعش": 15,
            "سطعش": 16, "ستطعش": 16,
            "سبعطعش": 17, "سبعتعش": 17,
            "تمنطعش": 18, "ثمانطعش": 18,
            "تسعطعش": 19, "تسعتعش": 19,
            "عشرين": 20, "عشرون": 20,
            "ثلاثين": 30, "ثلاثون": 30, "تلاثين": 30,
            "اربعين": 40, "اربعون": 40,
            "خمسين": 50, "خمسون": 50,
            "ستين": 60, "ستون": 60,
            "سبعين": 70, "سبعون": 70,
            "ثمانين": 80, "ثمانون": 80, "تمانين": 80,
            "تسعين": 90, "تسعون": 90,
            "ميه": 100, "مايه": 100, "مات": 100,
            "ميتين": 200, "ماتين": 200,
            "ثلاثميه": 300, "تلتميه": 300, "ثلاثمايه": 300,
            "اربعميه": 400, "اربعمايه": 400,
            "خمسميه": 500, "خمسمايه": 500,
            "ستميه": 600, "ستمايه": 600,
            "سبعميه": 700, "سبعمايه": 700,
            "ثمانميه": 800, "تمنميه": 800, "ثمانمايه": 800,
            "تسعميه": 900, "تسعمايه": 900,
            // Merged Iraqi spoken thousands frequently transcribed by Apple Speech
            "ثلاثتالاف": 3_000, "تلتالاف": 3_000, "تلاثتالاف": 3_000,
            "اربعتالاف": 4_000, "خمستالاف": 5_000, "خمسهتالاف": 5_000,
            "ستالاف": 6_000, "ستتالاف": 6_000, "سبعتالاف": 7_000,
            "تمنتالاف": 8_000, "ثمانتالاف": 8_000, "تسعتالاف": 9_000,
            "عشرتالاف": 10_000, "عشرهتالاف": 10_000
        ]

        var total: Double = 0
        var current: Double = 0
        var lastMultiplier: Double = 0
        var foundAnyNumber = false
        var pendingFraction: Double = 0

        for rawTok in rawTokens {
            // Strip leading "ب" or "و" attached to number words (e.g. "بعشره" -> "عشره", "وعشرين" -> "عشرين", "ونص" -> "نص")
            var tok = rawTok
            if numberValues[tok] == nil && tok != "الف" && tok != "الاف" && tok != "تالاف" && tok != "الفين" && tok != "مليون" && tok != "مليونين" && tok != "نص" && tok != "نصف" && tok != "ربع" {
                if (tok.hasPrefix("ب") || tok.hasPrefix("و")) && tok.count > 2 {
                    let stripped = String(tok.dropFirst())
                    if numberValues[stripped] != nil || ["الف", "الاف", "تالاف", "الفين", "مليون", "مليونين", "نص", "نصف", "ربع"].contains(stripped) {
                        tok = stripped
                    }
                }
            }

            if let num = Double(tok), num > 0 {
                // Apple Speech frequently transcribes "ألف" as "1000" after spoken numbers
                // e.g. "بخمسة وعشرين 1000" -> 25 * 1000 = 25,000
                if num == 1_000 && current > 0 && current < 1_000 {
                    total += current * 1_000
                    current = 0
                    lastMultiplier = 1_000
                    foundAnyNumber = true
                } else if num == 1_000_000 && current > 0 && current < 1_000 {
                    total += current * 1_000_000
                    current = 0
                    lastMultiplier = 1_000_000
                    foundAnyNumber = true
                } else {
                    current += num
                    if num == 1_000 { lastMultiplier = 1_000 }
                    if num == 1_000_000 { lastMultiplier = 1_000_000 }
                    foundAnyNumber = true
                }
            } else if let val = numberValues[tok] {
                if val >= 1_000 {
                    total += val
                    lastMultiplier = 1_000
                } else {
                    current += val
                }
                foundAnyNumber = true
            } else if tok == "نص" || tok == "نصف" {
                if lastMultiplier > 0 {
                    total += lastMultiplier * 0.5
                    lastMultiplier = 0
                    foundAnyNumber = true
                } else {
                    pendingFraction = 0.5
                }
            } else if tok == "ربع" {
                if lastMultiplier > 0 {
                    total += lastMultiplier * 0.25
                    lastMultiplier = 0
                    foundAnyNumber = true
                } else {
                    pendingFraction = 0.25
                }
            } else if tok == "مليونين" {
                total += 2_000_000
                current = 0
                lastMultiplier = 1_000_000
                foundAnyNumber = true
            } else if tok == "مليون" || tok == "ملايين" {
                if pendingFraction > 0 {
                    total += pendingFraction * 1_000_000
                    pendingFraction = 0
                } else {
                    let multBase = current > 0 ? current : 1
                    total += multBase * 1_000_000
                    current = 0
                }
                lastMultiplier = 1_000_000
                foundAnyNumber = true
            } else if tok == "الفين" {
                total += 2_000
                current = 0
                lastMultiplier = 1_000
                foundAnyNumber = true
            } else if tok == "الف" || tok == "الاف" || tok == "الوف" || tok == "تالاف" {
                if pendingFraction > 0 {
                    total += pendingFraction * 1_000
                    pendingFraction = 0
                } else {
                    let multBase = current > 0 ? current : 1
                    total += multBase * 1_000
                    current = 0
                }
                lastMultiplier = 1_000
                foundAnyNumber = true
            } else if tok == "و" {
                continue
            } else {
                // Non-number word encountered: if we already accumulated a valid amount, keep going in case of "مليون ... وميتين الف", else reset pendingFraction
                pendingFraction = 0
            }
        }

        let finalAmount = total + current
        return (foundAnyNumber && finalAmount > 0) ? finalAmount : nil
    }

    // MARK: - Rich Iraqi & MSA Category Matching

    private static func detectCategory(in norm: String, type: TransactionType, categories: [Category]) -> Category? {
        let hints: [(String, String, TransactionType)] = [
            // Food & Dining
            (#"(غداء|غده|تغديت|اتغديت|عشاء|عشه|تعشيت|اتعشيت|فطور|ريوك|تريكت|مطعم|اكل|شاورما|كباب|بيتزا|برغر|صمون|فلافل|كص|دجاج|تكه|مندي|برياني|وجبه|حلويات|كيك)"#, "المطاعم والطعام", .expense),
            // Fuel & Transport
            (#"(بنزين|وقود|عبيت|فولت|تاكسي|كريم|تكسي|كروه|سياره|صيانه|مواصلات|بلي|اوبر|بنشر|غسل سياره|دهن|كراج|باص|كيا|تكت|طيران|سفر)"#, "الوقود والمواصلات", .expense),
            // Shopping & Clothing
            (#"(ملابس|هدوم|حذاء|بنطرون|قميص|تيشيرت|جاكيت|عبايه|تسوق|مول|سوق|سوك|عطر|ساعه|مشتريات|شنطه|جنطه|نظاره|اكسسوار|موبايل|تلفون|كفر|شاحن)"#, "التسوق والملابس", .expense),
            // Groceries
            (#"(سوبرماركت|بقاله|خضار|فواكه|مسواك|مسواق|مواد غذائيه|ماركت|لحم|سمك|خبز|حليب|بيض|جبن|مي|ماء شرب)"#, "السوبرماركت", .expense),
            // Bills & Housing
            (#"(فاتوره|كهرباء|مولده|سحب|ماء|ايجار|سكن|بيت|منزل|غاز|قنينه|تنظيف|صيانه بيت|اثاث)"#, "الفواتير والسكن", .expense),
            // Health & Medical
            (#"(دواء|دوه|صيدليه|دكتور|طبيب|مستشفى|علاج|تحليل|اسنان|عياده|اشعه|سونار|فحص|عمليه)"#, "الصحة والعلاج", .expense),
            // Entertainment & Cafe
            (#"(قهوه|كهوه|كوفي|كافيه|جاي|شاي|نركيله|اركيله|ترفيه|سينما|العاب|بلي ستيشن|ببجي|نتفلكس|سبوتيفاي|نزهه|طلعه)"#, "الترفيه والقهوة", .expense),
            // Telecom & Internet
            (#"(انترنت|نت|رصيد|كارت|شحن|اتصالات|زين|اسياسيل|كورك|اشتراك|واي فاي|خط)"#, "الاتصالات والإنترنت", .expense),
            // Education
            (#"(كتاب|دوره|كورس|جامعه|كليه|مدرسه|تعليم|قرطاسيه|ملزمه|قسط|تطوير)"#, "التعليم والتطوير", .expense),
            // Income categories
            (#"(راتب|راتبي|معاش)"#, "الراتب", .income),
            (#"(من العمل|من الشغل|مشروع|عمل حر|عميل|شغل|تصميم|برمجه|تطوير|توصيل|بيع|بعت)"#, "العمل الحر والمشاريع", .income),
            (#"(ارباح|ربح|استثمار|اسهم|تجاره)"#, "الأرباح والاستثمار", .income),
            (#"(هديه|مكافا|عيديه|اكراميه)"#, "هدايا ومكافآت", .income)
        ]

        for (pat, catName, hintType) in hints where hintType == type && matches(pat, in: norm) {
            if let found = categories.first(where: { $0.nameAr == catName && $0.type == type }) {
                return found
            }
        }

        // Cross-check expense hints if type defaulted to expense
        for (pat, catName, _) in hints where matches(pat, in: norm) {
            if let found = categories.first(where: { $0.nameAr == catName && $0.type == type }) {
                return found
            }
        }

        return categories.first(where: { $0.type == type && $0.nameAr.contains("أخرى") })
            ?? categories.first(where: { $0.type == type })
    }

    // MARK: - Clean Description Builder (Never leaves "ألف" or numbers!)

    private static func buildCleanDescription(from rawClause: String, categoryName: String, type: TransactionType) -> String {
        let stripped = rawClause
            .replacingOccurrences(of: #"[\u200B-\u200F\u202A-\u202E\u2066-\u2069\u061C\uFEFF\u0640\u064B-\u065F\u0670]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "\u{00A0}", with: " ")

        let stopTokens: Set<String> = [
            // Action verbs & time words
            "سجل", "سجلي", "اضف", "ضيف", "اكتب", "احفظ", "حط", "خلي",
            "صرفت", "دفعت", "اشتريت", "شريت", "انطيت", "سددت", "حولت", "كلفني", "كلفتني", "اخذت", "استلمت", "قبضت", "حصلت", "اجاني", "اجتني", "انطوني", "نزل", "حولولي",
            "اليوم", "امس", "البارحه", "قبل", "يومين", "اسبوع", "اول", "فد", "تقريبا", "حوالي",
            // Numbers & multipliers & currencies
            "واحد", "احد", "اثنين", "ثلاث", "ثلاثه", "تلاث", "تلاثه", "اربع", "اربعه", "خمس", "خمسه", "ست", "سته", "سبع", "سبعه", "ثمان", "ثمانيه", "تمن", "تسع", "تسعه",
            "عشر", "عشره", "احدعش", "دعش", "اثنعش", "طناش", "تنعش", "ثلاثطعش", "تلطعش", "اربعطعش", "خمسطعش", "سطعش", "ستطعش", "سبعطعش", "تمنطعش", "تسعطعش",
            "عشرين", "ثلاثين", "تلاثين", "اربعين", "خمسين", "ستين", "سبعين", "ثمانين", "تمانين", "تسعين",
            "ميه", "مايه", "ميتين", "ثلاثميه", "تلتميه", "اربعميه", "خمسميه", "ستميه", "سبعميه", "ثمانميه", "تمنميه", "تسعميه",
            "ثلاثتالاف", "تلتالاف", "تلاثتالاف", "اربعتالاف", "خمستالاف", "ستالاف", "ستتالاف", "سبعتالاف", "تمنتالاف", "ثمانتالاف", "تسعتالاف", "عشرتالاف",
            "الف", "الاف", "الوف", "تالاف", "الفين", "مليون", "ملايين", "مليونين", "نص", "نصف", "ربع", "ورقه", "ورقتين", "اوراق", "ورقات", "شده", "شدتين", "شدات",
            "دينار", "عراقي", "دولار", "ريال", "درهم", "يورو", "iqd", "usd",
            // Connectors & prepositions
            "و", "ب", "بـ", "على", "علي", "ل", "لـ", "في", "من", "عن", "عند", "حق", "مال", "مبلغ", "قيمه", "سعر"
        ]

        let words = stripped.split(separator: " ").map { String($0) }
        var kept: [String] = []

        for word in words {
            let normWord = normalize(word)
                .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))

            if normWord.isEmpty { continue }
            // Drop any token that is pure digits or digits+الف/k
            if matches(#"^(?:ب)?\d+(?:[.,]\d+)?(?:الف|الاف|مليون|k)?$"#, in: normWord) { continue }
            if stopTokens.contains(normWord) { continue }

            // Also drop "و" or "ب" prefix glued to a number/unit word (e.g. "بعشره", "ونص", "والاف")
            if (normWord.hasPrefix("ب") || normWord.hasPrefix("و")) && normWord.count > 2 {
                let tail = String(normWord.dropFirst())
                if stopTokens.contains(tail) || matches(#"^\d+(?:[.,]\d+)?$"#, in: tail) {
                    continue
                }
            }

            // Clean Iraqi "عالـ" ("عالغده" -> "الغده", "عالبنزين" -> "البنزين") or "للـ" ("للبنزين" -> "البنزين")
            var displayWord = word.trimmingCharacters(in: CharacterSet(charactersIn: "،,.-:؛"))
            if displayWord.hasPrefix("عال") && displayWord.count > 3 {
                displayWord = "ال" + String(displayWord.dropFirst(3))
            } else if displayWord.hasPrefix("لل") && displayWord.count > 3 {
                displayWord = "ال" + String(displayWord.dropFirst(2))
            } else if displayWord.hasPrefix("بـ") && displayWord.count > 2 {
                displayWord = String(displayWord.dropFirst(2))
            }

            if !displayWord.isEmpty {
                kept.append(displayWord)
            }
        }

        let joined = kept.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if joined.count < 2 {
            if !categoryName.contains("أخرى") {
                return categoryName
            }
            return type == .income ? "إيراد عام" : "مصروف عام"
        }
        return joined
    }

    // MARK: - Regex Helpers

    private static func matches(_ pattern: String, in text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func firstGroup(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }
}
