//
//  LaunchConfigTests.swift
//  AppsFlyerAdobeExtensionTests
//

import XCTest
@testable import AppsFlyerAdobeAEPExtension

final class LaunchConfigTests: XCTestCase {
    private func config(_ trackAttribution: Any?, _ setting: Any? = "all") -> LaunchConfig? {
        LaunchConfig.from(TestConfig.launch(trackAttribution: trackAttribution, setting: setting))
    }

    func testOnlyTrueOrOneEnablesFlag() {
        XCTAssertEqual(config(true)?.trackAttribution, true)
        XCTAssertEqual(config(NSNumber(value: true))?.trackAttribution, true)
        XCTAssertEqual(config(NSNumber(value: 1))?.trackAttribution, true)
        XCTAssertEqual(config(1)?.trackAttribution, true)

        XCTAssertEqual(config(false)?.trackAttribution, false)
        XCTAssertEqual(config(0)?.trackAttribution, false)
        XCTAssertEqual(config(2)?.trackAttribution, false)
        XCTAssertEqual(config(1.9)?.trackAttribution, false)
        XCTAssertEqual(config("true")?.trackAttribution, false)
        XCTAssertEqual(config("1")?.trackAttribution, false)
        XCTAssertEqual(config(NSNull())?.trackAttribution, false)
    }

    func testEmptyConfigDoesNotResolve() {
        XCTAssertNil(LaunchConfig.from(nil))
        XCTAssertNil(LaunchConfig.from([:]))
    }

    func testConfigWithoutAppsFlyerKeysDoesNotResolve() {
        XCTAssertNil(LaunchConfig.from(["global.privacy": "optedout", "appsFlyerDevKey": "dev-key", "appsFlyerAppId": "id123"]))
    }

    func testFlagMissingResolvesDisabled() {
        let resolved = LaunchConfig.from([AppsFlyerConstants.AF_IAE_SETTINGS: "actions"])
        XCTAssertEqual(resolved, LaunchConfig(trackAttribution: false, eventSetting: "actions"))
    }

    func testMissingOrNonStringSettingBecomesNone() {
        XCTAssertEqual(config(true, nil)?.eventSetting, "none")
        XCTAssertEqual(config(true, 3)?.eventSetting, "none")
        XCTAssertEqual(config(true, NSNull())?.eventSetting, "none")
        XCTAssertEqual(config(true, "states")?.eventSetting, "states")
    }
}
