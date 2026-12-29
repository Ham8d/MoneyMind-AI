import Foundation

/// Converts between Western (0-9) and Eastern Arabic-Indic (٠-٩) numerals
/// so Iraqi & Arabic users can input or view numbers in either style effortlessly.
enum ArabicNumberConverter {
    private static let arabicToWesternMap: [Character: Character] = [
        "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
        "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
        "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4",
        "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9",
        "٫": ".", "٬": ","
    ]

    private static let westernToArabicMap: [Character: Character] = [
        "0": "٠", "1": "١", "2": "٢", "3": "٣", "4": "٤",
        "5": "٥", "6": "٦", "7": "٧", "8": "٨", "9": "٩"
    ]

    static func toWesternDigits(_ text: String) -> String {
        String(text.map { arabicToWesternMap[$0] ?? $0 })
    }

    static func toArabicDigits(_ text: String) -> String {
        String(text.map { westernToArabicMap[$0] ?? $0 })
    }

    static func parseDouble(from input: String) -> Double? {
        let normalized = toWesternDigits(input)
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(normalized)
    }
}
