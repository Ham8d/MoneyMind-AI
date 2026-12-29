import XCTest
@testable import MoneyMindAI

final class MoneyMindAITests: XCTestCase {
    func testArabicNumberConverterToWestern() {
        XCTAssertEqual(ArabicNumberConverter.toWesternDigits("٢٥٠٠٠"), "25000")
        XCTAssertEqual(ArabicNumberConverter.parseDouble(from: "٧٥,٠٠٠"), 75000)
    }

    func testArabicNumberConverterToArabic() {
        XCTAssertEqual(ArabicNumberConverter.toArabicDigits("1500000"), "١٥٠٠٠٠٠")
    }

    func testCurrencyFormatterIQD() {
        let western = CurrencyFormatter.format(25000, currency: "IQD", numberFormat: .western)
        XCTAssertEqual(western, "25,000 د.ع")

        let arabic = CurrencyFormatter.format(10000, currency: "IQD", numberFormat: .arabic)
        XCTAssertEqual(arabic, "١٠,٠٠٠ د.ع")
    }

    func testIraqiArabicParserHandlesInvisibleUnicodeMarksAndThousands() {
        let sample = "صرفت \u{200E}٢٥\u{200E} ألف"
        let res = IraqiArabicFinancialParser.extractDrafts(
            from: sample,
            defaultCurrency: "IQD",
            categories: [],
            memories: []
        )
        XCTAssertFalse(res.needsClarification)
        XCTAssertEqual(res.drafts.count, 1)
        XCTAssertEqual(res.drafts.first?.amount, 25_000)
        XCTAssertNotEqual(res.drafts.first?.description, "ألف")
        XCTAssertNotEqual(res.drafts.first?.description, "الف")
    }

    func testIraqiArabicParserCompositionalSpokenNumbers() {
        let norm1 = IraqiArabicFinancialParser.normalize("دفعت خمسة وعشرين ألف للبنزين")
        XCTAssertEqual(IraqiArabicFinancialParser.parseAmount(in: norm1)?.amount, 25_000)

        let norm2 = IraqiArabicFinancialParser.normalize("استلمت راتبي مليون وميتين ألف")
        XCTAssertEqual(IraqiArabicFinancialParser.parseAmount(in: norm2)?.amount, 1_200_000)

        let norm3 = IraqiArabicFinancialParser.normalize("اشتريت ملابس بورقة ونص")
        let p3 = IraqiArabicFinancialParser.parseAmount(in: norm3)
        XCTAssertEqual(p3?.amount, 150)
        XCTAssertEqual(p3?.currencyOverride, "USD")
    }
}
