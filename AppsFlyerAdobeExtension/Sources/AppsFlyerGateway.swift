//
//  AppsFlyerGateway.swift
//  AppsFlyerAdobeExtension
//

import AppsFlyerLib

/// The only AppsFlyer SDK calls that the bridge makes.
/// The host app owns the SDK setup and start, so this protocol has no setter and no lifecycle call.
protocol AppsFlyerGateway: AnyObject {
    var isStopped: Bool { get }
    var appsFlyerUID: String { get }
    var sdkVersion: String { get }
    func registerAdapterListener(_ listener: AdapterListener) -> AdapterReporter?
    func unregisterAdapterListener(_ listener: AdapterListener)
}

final class DefaultAppsFlyerGateway: AppsFlyerGateway {
    var isStopped: Bool { AppsFlyerLib.shared().isStopped }

    var appsFlyerUID: String { AppsFlyerLib.shared().getAppsFlyerUID() }

    var sdkVersion: String { AppsFlyerLib.shared().getSdkVersion() }

    func registerAdapterListener(_ listener: AdapterListener) -> AdapterReporter? {
        AppsFlyerLib.shared().registerAdapterListener(listener)
    }

    func unregisterAdapterListener(_ listener: AdapterListener) {
        AppsFlyerLib.shared().unregisterAdapterListener(listener)
    }
}
