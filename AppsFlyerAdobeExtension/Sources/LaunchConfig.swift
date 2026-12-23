//
//  LaunchConfig.swift
//  AppsFlyerAdobeExtension
//

import Foundation

/// The Launch value that selects which Adobe events go to AppsFlyer as in-app events.
enum InAppEventSetting: String {
    case all, actions, states, none
}

/// The two AppsFlyer settings that the bridge reads from the Adobe Launch configuration.
struct LaunchConfig: Equatable {
    let trackAttribution: Bool
    let eventSetting: InAppEventSetting

    static func from(_ sharedState: [String: Any]?) -> LaunchConfig? {
        // A configuration without AppsFlyer keys (for example a privacy update) must not drop cached data.
        guard let sharedState = sharedState,
              sharedState[AppsFlyerConstants.AF_TRACK_ATTR_KEY] != nil || sharedState[AppsFlyerConstants.AF_IAE_SETTINGS] != nil
        else { return nil }
        return LaunchConfig(
            trackAttribution: isEnabled(sharedState[AppsFlyerConstants.AF_TRACK_ATTR_KEY]),
            // A missing or unknown value sends no events.
            eventSetting: (sharedState[AppsFlyerConstants.AF_IAE_SETTINGS] as? String).flatMap(InAppEventSetting.init(rawValue:)) ?? .none
        )
    }

    // The Adobe iOS JSON parser gives both Booleans and numbers as NSNumber: true and 1 enable, nothing else does.
    private static func isEnabled(_ value: Any?) -> Bool {
        (value as? NSNumber)?.doubleValue == 1
    }
}
