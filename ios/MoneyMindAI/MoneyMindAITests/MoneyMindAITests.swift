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

    func testTransactionTypeLabels() {
        XCTAssertEqual(TransactionType.expense.titleAr, "مصروف")
        XCTAssertEqual(TransactionType.income.titleAr, "إيراد")
    }
}
