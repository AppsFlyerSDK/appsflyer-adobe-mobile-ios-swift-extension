//
//  TestHelpers.swift
//  AppsFlyerAdobeExtensionTests
//

import AEPCore
import Foundation
@testable import AppsFlyerAdobeAEPExtension

enum TestEvents {
    static func analytics(action: String? = nil, state: String? = nil, contextData: [String: Any] = [:]) -> Event {
        var data: [String: Any] = ["contextdata": contextData]
        action.map { data["action"] = $0 }
        state.map { data["state"] = $0 }
        return Event(name: "Analytics Track", type: EventType.genericTrack, source: EventSource.requestContent, data: data)
    }

    static func edge(name: String = "Edge Event", xdm: [String: Any] = [:], data: [String: Any]? = nil) -> Event {
        var eventData: [String: Any] = ["xdm": xdm]
        data.map { eventData["data"] = $0 }
        return Event(name: name, type: EventType.edge, source: EventSource.requestContent, data: eventData)
    }

    static func sharedStateChange(owner: String) -> Event {
        Event(name: "Shared state change", type: EventType.hub, source: EventSource.sharedState, data: ["stateowner": owner])
    }
}

enum TestConfig {
    static func launch(trackAttribution: Any? = true, setting: Any? = "all") -> [String: Any] {
        var config: [String: Any] = ["global.privacy": "optedin"]
        trackAttribution.map { config[AppsFlyerConstants.AF_TRACK_ATTR_KEY] = $0 }
        setting.map { config[AppsFlyerConstants.AF_IAE_SETTINGS] = $0 }
        return config
    }

    static func resolved(trackAttribution: Bool = true, setting: InAppEventSetting = .all) -> LaunchConfig {
        LaunchConfig(trackAttribution: trackAttribution, eventSetting: setting)
    }

    static let firstLaunchConversion: [String: Any] = [
        "is_first_launch": NSNumber(value: true),
        "af_status": "Non-organic",
        "media_source": "test_source",
        "campaign": "test_campaign",
    ]

    static let laterLaunchConversion: [String: Any] = [
        "is_first_launch": NSNumber(value: false),
        "af_status": "Non-organic",
        "media_source": "test_source",
    ]
}

extension TestableExtensionRuntime {
    func setIdentity(ecid: String?) {
        simulateSharedState(for: AppsFlyerConstants.IDENTITY_OWNER,
                            data: (ecid.map { ["mid": $0] } ?? [:], .set))
    }

    func setIdentityRegistered(_ registered: Bool) {
        let extensions: [String: Any] = registered ? [AppsFlyerConstants.IDENTITY_OWNER: ["version": "5.0.0"]] : [:]
        simulateSharedState(for: AppsFlyerConstants.EVENT_HUB_OWNER, data: (["extensions": extensions], .set))
    }

    func setConfiguration(_ config: [String: Any]) {
        simulateSharedState(for: AppsFlyerConstants.CONFIGURATION_OWNER, data: (config, .set))
    }
}
