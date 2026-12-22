//
//  PayloadMapping.swift
//  AppsFlyerAdobeExtension
//

import Foundation

/// Maps payloads between AppsFlyer and Adobe: prefixed context data for Adobe, and revenue values for AppsFlyer in-app events.
enum PayloadMapping {
    private static let revenueKey = "revenue"
    private static let currencyKey = "currency"
    static let afRevenue = "af_revenue"
    static let afCurrency = "af_currency"
    private static let posix = Locale(identifier: "en_US_POSIX")

    /// Context data for Adobe: every key gets the `appsflyer.` prefix and every value becomes a string.
    static func prefixedWithAppsflyerDot(_ map: [String: Any]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: map.map { ("appsflyer.\($0.key)", contextValue($0.value)) })
    }

    /// Deep link context data for Adobe: keys get the `appsflyer.af_engagement_` prefix.
    static func prefixedAsEngagement(_ clickEvent: [String: Any]?) -> [String: String] {
        prefixedWithAppsflyerDot(Dictionary(uniqueKeysWithValues: (clickEvent ?? [:]).map { ("af_engagement_\($0.key)", $0.value) }))
    }

    // Booleans become "1" / "0", so Adobe reports from earlier plugin versions keep matching.
    static func contextValue(_ value: Any) -> String {
        if let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() {
            return number.boolValue ? "1" : "0"
        }
        return String(describing: value)
    }

    // Analytics keeps the original keys. Edge replaces them.
    static func withAfRevenueAndCurrency(_ map: [String: Any], keepOriginals: Bool) -> [String: Any] {
        var result = map
        if let revenue = map[revenueKey] {
            if let value = revenueString(revenue) {
                result[afRevenue] = value
                if !keepOriginals { result[revenueKey] = nil }
            } else {
                AppsFlyerAdobeExtensionLogger.warning("Unsupported revenue type \(type(of: revenue)), af_revenue not set")
            }
        }
        if let currency = map[currencyKey] {
            result[afCurrency] = String(describing: currency)
            if !keepOriginals { result[currencyKey] = nil }
        }
        return result
    }

    // A plain decimal string: no exponent, no locale.
    private static func revenueString(_ revenue: Any) -> String? {
        if let string = revenue as? String { return string }
        guard let number = revenue as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let decimal: Decimal?
        if let decimalNumber = number as? NSDecimalNumber {
            decimal = decimalNumber.decimalValue
        } else if CFNumberIsFloatType(number) {
            // The shortest Swift text of a Double ("0.1", "1e-07") parsed as Decimal keeps the value the caller passed.
            let double = number.doubleValue
            decimal = double.isFinite ? Decimal(string: "\(double)", locale: posix) : nil
        } else {
            return number.stringValue
        }
        guard let value = decimal, !value.isNaN else { return nil }
        return NSDecimalNumber(decimal: value).stringValue
    }
}
