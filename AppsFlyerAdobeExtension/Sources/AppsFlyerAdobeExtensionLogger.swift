//
//  AppsFlyerAdobeExtensionLogger.swift
//  AppsFlyerAdobeExtension
//

import AEPServices

enum AppsFlyerAdobeExtensionLogger {
    enum Level { case debug, warning, error }

    private static let label = AppsFlyerConstants.FRIENDLY_NAME

    /// Tests read the log lines here. Production code leaves it nil.
    static var observer: ((Level, String) -> Void)?

    static func debug(_ message: String) {
        observer?(.debug, message)
        Log.debug(label: label, message)
    }

    static func warning(_ message: String) {
        observer?(.warning, message)
        Log.warning(label: label, message)
    }

    static func error(_ message: String) {
        observer?(.error, message)
        Log.error(label: label, message)
    }
}
