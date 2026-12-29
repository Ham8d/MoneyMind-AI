import Foundation

enum DateHelpers {
    private static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseISO(_ string: String) -> Date {
        if let d = isoWithFractional.date(from: string) { return d }
        if let d = isoStandard.date(from: string) { return d }
        return Date()
    }

    static func toISOString(_ date: Date) -> String {
        isoWithFractional.string(from: date)
    }

    static func formatArabicDate(_ date: Date, numberFormat: NumberDisplayFormat = .western) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar_IQ")
        formatter.dateFormat = "d MMMM yyyy"
        let text = formatter.string(from: date)
        return numberFormat == .arabic ? ArabicNumberConverter.toArabicDigits(text) : ArabicNumberConverter.toWesternDigits(text)
    }

    static func formatArabicDateTime(_ date: Date, numberFormat: NumberDisplayFormat = .western) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar_IQ")
        formatter.dateFormat = "d MMM yyyy • h:mm a"
        let text = formatter.string(from: date)
        return numberFormat == .arabic ? ArabicNumberConverter.toArabicDigits(text) : ArabicNumberConverter.toWesternDigits(text)
    }

    static func relativeDayHeader(_ date: Date, numberFormat: NumberDisplayFormat = .western) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "اليوم" }
        if cal.isDateInYesterday(date) { return "أمس" }
        return formatArabicDate(date, numberFormat: numberFormat)
    }

    static func shortDayLabel(from yyyyMMdd: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: yyyyMMdd) else { return yyyyMMdd }
        let out = DateFormatter()
        out.locale = Locale(identifier: "ar_IQ")
        out.dateFormat = "d/M"
        return ArabicNumberConverter.toWesternDigits(out.string(from: date))
    }
}
