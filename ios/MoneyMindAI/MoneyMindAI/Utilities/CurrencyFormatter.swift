import Foundation

enum NumberDisplayFormat: String, Codable, CaseIterable, Identifiable {
    case western = "western"
    case arabic = "arabic"

    var id: String { rawValue }

    var titleAr: String {
        switch self {
        case .western: return "أرقام إنجليزية (123)"
        case .arabic: return "أرقام عربية (١٢٣)"
        }
    }

    var shortTitleAr: String {
        switch self {
        case .western: return "إنجليزية (123)"
        case .arabic: return "عربية (١٢٣)"
        }
    }
}

enum SupportedCurrency: String, CaseIterable, Identifiable {
    case iqd = "IQD"
    case usd = "USD"
    case sar = "SAR"
    case aed = "AED"
    case jod = "JOD"
    case kwd = "KWD"
    case eur = "EUR"

    var id: String { rawValue }

    var symbolAr: String {
        switch self {
        case .iqd: return "د.ع"
        case .usd: return "$"
        case .sar: return "ر.س"
        case .aed: return "د.إ"
        case .jod: return "د.أ"
        case .kwd: return "د.ك"
        case .eur: return "€"
        }
    }

    var nameAr: String {
        switch self {
        case .iqd: return "الدينار العراقي (IQD)"
        case .usd: return "الدولار الأمريكي (USD)"
        case .sar: return "الريال السعودي (SAR)"
        case .aed: return "الدرهم الإماراتي (AED)"
        case .jod: return "الدينار الأردني (JOD)"
        case .kwd: return "الدينار الكويتي (KWD)"
        case .eur: return "اليورو (EUR)"
        }
    }
}

enum CurrencyFormatter {
    static func symbol(for code: String) -> String {
        SupportedCurrency(rawValue: code.uppercased())?.symbolAr ?? code.uppercased()
    }

    static func format(
        _ amount: Double,
        currency: String = "IQD",
        numberFormat: NumberDisplayFormat = .western,
        showSign: Bool = false,
        masked: Bool = false
    ) -> String {
        if masked {
            return "••••••"
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.groupingSeparator = ","
        formatter.maximumFractionDigits = currency.uppercased() == "IQD" ? 0 : 2
        formatter.minimumFractionDigits = 0

        let absValue = abs(amount)
        let formattedNumber = formatter.string(from: NSNumber(value: absValue)) ?? "\(absValue)"
        let localizedDigits = numberFormat == .arabic
            ? ArabicNumberConverter.toArabicDigits(formattedNumber)
            : formattedNumber

        let signPrefix: String
        if showSign {
            signPrefix = amount > 0 ? "+" : (amount < 0 ? "-" : "")
        } else {
            signPrefix = amount < 0 ? "-" : ""
        }

        return "\(signPrefix)\(localizedDigits) \(symbol(for: currency))"
    }

    static func formatCompact(
        _ amount: Double,
        numberFormat: NumberDisplayFormat = .western,
        masked: Bool = false
    ) -> String {
        if masked {
            return "•••"
        }
        let absVal = abs(amount)
        let raw: String
        if absVal >= 1_000_000 {
            raw = String(format: "%.1fM", amount / 1_000_000)
        } else if absVal >= 1_000 {
            raw = String(format: "%.0fK", amount / 1_000)
        } else {
            raw = String(format: "%.0f", amount)
        }
        return numberFormat == .arabic ? ArabicNumberConverter.toArabicDigits(raw) : raw
    }
}
