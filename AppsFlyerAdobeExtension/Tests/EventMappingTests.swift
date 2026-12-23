//
//  EventMappingTests.swift
//  AppsFlyerAdobeExtensionTests
//

import XCTest
@testable import AppsFlyerAdobeAEPExtension

final class EventMappingTests: XCTestCase {
    private func afRevenue(_ revenue: Any) -> Any? {
        PayloadMapping.withAfRevenueAndCurrency(["revenue": revenue], keepOriginals: true)["af_revenue"]
    }

    func testNumericRevenueBecomesDecimalString() {
        XCTAssertEqual(afRevenue(12) as? String, "12")
        XCTAssertEqual(afRevenue(Int64(9_007_199_254_740_993)) as? String, "9007199254740993")
        XCTAssertEqual(afRevenue(0.1) as? String, "0.1")
        XCTAssertEqual(afRevenue(19.99) as? String, "19.99")
        XCTAssertEqual(afRevenue(Float(2.5)) as? String, "2.5")
        XCTAssertEqual(afRevenue(Decimal(string: "10.50")!) as? String, "10.5")
        XCTAssertEqual(afRevenue(NSDecimalNumber(string: "3.25")) as? String, "3.25")
        XCTAssertEqual(afRevenue(NSNumber(value: 7.0)) as? String, "7")
    }

    func testRevenueHasNoExponent() {
        XCTAssertEqual(afRevenue(1e-7) as? String, "0.0000001")
        XCTAssertEqual(afRevenue(1e21) as? String, "1000000000000000000000")
    }

    func testRevenueFormatIgnoresLocale() {
        // Swift and NSDecimalNumber formatting never reads the device locale: no grouping, "." as the separator.
        XCTAssertEqual(afRevenue(1234.5) as? String, "1234.5")
        XCTAssertEqual(afRevenue(NSDecimalNumber(string: "1234,5", locale: Locale(identifier: "de_DE"))) as? String, "1234.5")
    }

    func testUnsupportedRevenueLeftUnchanged() {
        for revenue: Any in [true, ["amount": 1], Double.nan, Double.infinity] {
            let mapped = PayloadMapping.withAfRevenueAndCurrency(["revenue": revenue], keepOriginals: false)
            XCTAssertNil(mapped["af_revenue"], "\(revenue)")
            XCTAssertNotNil(mapped["revenue"], "\(revenue)")
        }
    }

    func testNonStringCurrencyStringified() {
        let mapped = PayloadMapping.withAfRevenueAndCurrency(["currency": 978], keepOriginals: false)
        XCTAssertEqual(mapped["af_currency"] as? String, "978")
        XCTAssertNil(mapped["currency"])
    }

    func testStringRevenueAndCurrencyPassAsIs() {
        let kept = PayloadMapping.withAfRevenueAndCurrency(["revenue": "1,5", "currency": "EUR", "sku": "a"], keepOriginals: true)
        XCTAssertEqual(kept["af_revenue"] as? String, "1,5")
        XCTAssertEqual(kept["af_currency"] as? String, "EUR")
        XCTAssertEqual(kept["revenue"] as? String, "1,5")
        XCTAssertEqual(kept["currency"] as? String, "EUR")
        XCTAssertEqual(kept["sku"] as? String, "a")

        let replaced = PayloadMapping.withAfRevenueAndCurrency(["revenue": "5", "currency": "EUR"], keepOriginals: false)
        XCTAssertEqual(Set(replaced.keys), ["af_revenue", "af_currency"])
        // No default currency is added.
        XCTAssertNil(PayloadMapping.withAfRevenueAndCurrency(["revenue": "5"], keepOriginals: true)["af_currency"])
    }
}
