//
//  AdobeAppsFlyerBridgeTests.swift
//  AppsFlyerAdobeExtensionTests
//

@testable import AEPCore
import AppsFlyerLib
import XCTest
@testable import AppsFlyerAdobeAEPExtension

private let attribution = "AppsFlyer Attribution Data"
private let engagement = "AppsFlyer Engagement Data"

/// Identity has no ECID at the first read and has one at every later read.
private final class EcidAppearsRuntime: TestableExtensionRuntime {
    private(set) var identityReads = 0

    override func getSharedState(extensionName: String, event: Event?, barrier: Bool, resolution: SharedStateResolution) -> SharedStateResult? {
        guard extensionName == AppsFlyerConstants.IDENTITY_OWNER else {
            return super.getSharedState(extensionName: extensionName, event: event, barrier: barrier, resolution: resolution)
        }
        identityReads += 1
        return SharedStateResult(status: .set, value: identityReads == 1 ? [:] : ["mid": "late-ecid"])
    }
}

private struct TestError: Error {}

final class AdobeAppsFlyerBridgeTests: XCTestCase {
    private var appsFlyer: FakeAppsFlyerGateway!
    private var adobe: FakeAdobeGateway!
    private var runtime: TestableExtensionRuntime!
    private var bridge: AdobeAppsFlyerBridge!
    private var logs: [(level: AppsFlyerAdobeExtensionLogger.Level, message: String)] = []
    private let logLock = NSLock()

    override func setUp() {
        super.setUp()
        appsFlyer = FakeAppsFlyerGateway()
        adobe = FakeAdobeGateway()
        runtime = TestableExtensionRuntime()
        runtime.setIdentityRegistered(false)
        bridge = AdobeAppsFlyerBridge(appsFlyer: appsFlyer, adobe: adobe)
        logs = []
        AppsFlyerAdobeExtensionLogger.observer = { [weak self] level, message in
            guard let self = self else { return }
            self.logLock.lock(); defer { self.logLock.unlock() }
            self.logs.append((level, message))
        }
    }

    override func tearDown() {
        AppsFlyerAdobeExtensionLogger.observer = nil
        super.tearDown()
    }

    private var reporter: FakeAdapterReporter { appsFlyer.reporter! }

    private func attach(config: LaunchConfig? = TestConfig.resolved()) {
        bridge.attach(runtime)
        if let config = config { bridge.onConfiguration(config) }
    }

    private func conversion(_ extra: [String: Any] = [:]) -> [String: Any] {
        TestConfig.firstLaunchConversion.merging(extra) { _, new in new }
    }

    private var attributionActions: [[String: String]] {
        adobe.actions.filter { $0.action == attribution }.map(\.contextData)
    }

    // MARK: - Registration

    func testConnectsAndReportsPluginInfoOnCreate() {
        bridge.attach(runtime)

        XCTAssertEqual(appsFlyer.registerCount, 1)
        XCTAssertEqual(reporter.pluginInfos.count, 1)
        XCTAssertEqual(reporter.pluginInfos.first?.plugin, .adobeSwiftAEP)
        XCTAssertEqual(reporter.pluginInfos.first?.version, AppsFlyerConstants.EXTENSION_VERSION)
        XCTAssertEqual(reporter.pluginInfos.first?.additionalParams, ["Adobe version": "5.x"])
    }

    func testSecondInstanceDoesNotReconnect() {
        bridge.attach(runtime)
        bridge.attach(TestableExtensionRuntime())

        XCTAssertEqual(appsFlyer.registerCount, 1)
        XCTAssertEqual(reporter.pluginInfos.count, 1)
    }

    func testRegistrationFailureDoesNotBlockRetry() {
        appsFlyer.queueRegistrationResults(nil)
        bridge.attach(runtime)
        XCTAssertTrue(reporter.pluginInfos.isEmpty)

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(appsFlyer.registerCount, 2)
        XCTAssertEqual(reporter.pluginInfos.count, 1)
    }

    func testUnregisterDisconnectsAndStopsForwarding() {
        attach()
        bridge.detach(runtime)

        bridge.onConversionDataReady(data: conversion())
        bridge.onDeepLink(status: .found, clickEvent: ["a": "b"], error: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(appsFlyer.unregisterCount, 1)
        XCTAssertTrue(adobe.actions.isEmpty)
        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testDetachFromAnotherRuntimeIsIgnored() {
        attach()
        bridge.detach(TestableExtensionRuntime())

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(appsFlyer.unregisterCount, 0)
        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testCachedConversionDroppedOnDetach() {
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())
        bridge.detach(runtime)
        attach()

        XCTAssertTrue(adobe.actions.isEmpty)
    }

    func testConfigurationForgottenOnDetach() {
        attach()
        bridge.detach(runtime)
        attach(config: nil)

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testAttachAfterDetachConnectsAgain() {
        attach()
        bridge.detach(runtime)
        attach()
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(appsFlyer.registerCount, 2)
        XCTAssertEqual(reporter.pluginInfos.count, 1, "plugin info is reported once per process")
        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testKeptEventsDroppedOnUnregister() {
        attach(config: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
        bridge.detach(runtime)
        attach()

        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testRegistrationRetriedAfterStoppedSdk() {
        appsFlyer.stopped = true
        bridge.attach(runtime)
        XCTAssertTrue(reporter.pluginInfos.isEmpty)

        appsFlyer.stopped = false
        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(appsFlyer.registerCount, 2)
        XCTAssertEqual(reporter.pluginInfos.count, 1)
    }

    func testRegistersAgainAfterStopAndStart() {
        attach()
        appsFlyer.stopped = true
        bridge.onAdobeEvent(TestEvents.analytics(action: "while_stopped"))
        appsFlyer.stopped = false
        bridge.onAdobeEvent(TestEvents.analytics(action: "after_start"))

        XCTAssertEqual(appsFlyer.registerCount, 2)
        XCTAssertEqual(reporter.eventNames, ["after_start"])
        XCTAssertEqual(reporter.pluginInfos.count, 1)
    }

    func testConfigurationWhileStoppedDoesNotRegister() {
        appsFlyer.stopped = true
        bridge.attach(runtime)
        bridge.onConfiguration(TestConfig.resolved())
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(appsFlyer.registerCount, 1)
    }

    func testRetryOnAdobeEventReportsThatEvent() {
        appsFlyer.queueRegistrationResults(nil, nil)
        attach()

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(appsFlyer.registerCount, 3)
        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testQueuedEventsReportedAfterRetry() {
        appsFlyer.queueRegistrationResults(nil)
        attach(config: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "first"))
        bridge.onAdobeEvent(TestEvents.analytics(action: "second"))

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(reporter.eventNames, ["first", "second"])
    }

    func testFailedRegistrationWarnsOnlyOnce() {
        appsFlyer.queueRegistrationResults(nil, nil, nil)
        attach()
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        let warnings = logs.filter { $0.level == .warning && $0.message.contains("no adapter reporter") }
        XCTAssertEqual(appsFlyer.registerCount, 3)
        XCTAssertEqual(warnings.count, 1)
    }

    func testNoRetryWhenRegistered() {
        attach()
        bridge.onConfiguration(TestConfig.resolved())
        bridge.onAdobeEvent(TestEvents.analytics(action: "a"))
        bridge.onAdobeEvent(TestEvents.edge(name: "b"))

        XCTAssertEqual(appsFlyer.registerCount, 1)
    }

    func testNoRetryAfterDetach() {
        attach()
        bridge.detach(runtime)
        bridge.onConfiguration(TestConfig.resolved())
        bridge.onAdobeEvent(TestEvents.analytics(action: "a"))

        XCTAssertEqual(appsFlyer.registerCount, 1)
    }

    func testDetachDuringRegistrationUnregistersLateListener() {
        appsFlyer.onRegister = { [unowned self] in self.bridge.detach(self.runtime) }
        bridge.attach(runtime)
        appsFlyer.onRegister = nil

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(appsFlyer.unregisterCount, 2, "detach and the late registration")
        XCTAssertTrue(reporter.pluginInfos.isEmpty)
        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testFailedEventDoesNotStopTheRest() {
        attach(config: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "first"))
        bridge.onAdobeEvent(Event(name: "broken", type: EventType.genericTrack, source: EventSource.requestContent,
                                  data: ["action": "broken", "contextdata": "not a map"]))
        bridge.onAdobeEvent(Event(name: "broken edge", type: EventType.edge, source: EventSource.requestContent,
                                  data: ["xdm": "not a map", "data": 7]))
        bridge.onAdobeEvent(Event(name: "no data", type: EventType.genericTrack, source: EventSource.requestContent, data: nil))
        bridge.onAdobeEvent(TestEvents.analytics(action: "last"))

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(reporter.eventNames, ["first", "broken", "broken edge", "last"])
    }

    func testNeverOwnsSdkLifecycle() {
        attach()
        bridge.onConversionDataReady(data: conversion())
        bridge.onDeepLink(status: .found, clickEvent: ["a": "b"], error: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
        bridge.onAdobeEvent(TestEvents.edge(name: "edge"))
        bridge.detach(runtime)

        // AppsFlyerGateway has no setters and no start, so the compiler blocks lifecycle calls.
        // This test pins how the bridge uses the calls it has: one registration, one unregistration.
        XCTAssertEqual(appsFlyer.registerCount, 1)
        XCTAssertEqual(appsFlyer.unregisterCount, 1)
    }

    // The deep link delegate is not checked here: in a unit test the SDK getter does not return it.
    func testHostDelegateStaysInPlace() {
        final class HostListener: NSObject, AppsFlyerLibDelegate {
            func onConversionDataSuccess(_ conversionInfo: [AnyHashable: Any]) {}
            func onConversionDataFail(_ error: Error) {}
        }
        let sdk = AppsFlyerLib.shared()
        let oldDelegate = sdk.delegate
        defer { sdk.delegate = oldDelegate }
        let host = HostListener()
        sdk.delegate = host
        XCTAssertTrue(sdk.delegate === host, "precondition: the SDK returns the delegate that was set")
        let realBridge = AdobeAppsFlyerBridge(appsFlyer: DefaultAppsFlyerGateway(), adobe: adobe)

        realBridge.attach(runtime)
        realBridge.onConfiguration(LaunchConfig.from(TestConfig.launch()))
        realBridge.onConversionDataReady(data: conversion())
        realBridge.onDeepLink(status: .found, clickEvent: ["a": "b"], error: nil)
        realBridge.detach(runtime)

        XCTAssertTrue(sdk.delegate === host)
    }

    func testNeverChangesTheRealSdkSettings() {
        let sdk = AppsFlyerLib.shared()
        let before = (sdk.appsFlyerDevKey, sdk.appleAppID, sdk.customerUserID, sdk.currencyCode, sdk.isDebug, sdk.isStopped)
        let delegateBefore = sdk.delegate
        let realBridge = AdobeAppsFlyerBridge(appsFlyer: DefaultAppsFlyerGateway(), adobe: adobe)

        realBridge.attach(runtime)
        realBridge.onConfiguration(LaunchConfig.from(TestConfig.launch().merging(
            ["appsFlyerDevKey": "launch-dev-key", "appsFlyerAppId": "id000", "appsFlyerIsDebug": true]) { _, new in new }))
        realBridge.detach(runtime)

        XCTAssertEqual(sdk.appsFlyerDevKey, before.0)
        XCTAssertEqual(sdk.appleAppID, before.1)
        XCTAssertEqual(sdk.customerUserID, before.2)
        XCTAssertEqual(sdk.currencyCode, before.3)
        XCTAssertEqual(sdk.isDebug, before.4)
        XCTAssertEqual(sdk.isStopped, before.5)
        XCTAssertTrue(sdk.delegate === delegateBefore)
    }

    func testIgnoresHostOwnedLaunchKeys() {
        let launch = TestConfig.launch().merging(
            ["appsFlyerDevKey": "launch-dev-key", "appsFlyerAppId": "id000", "appsFlyerIsDebug": true]) { _, new in new }
        attach(config: LaunchConfig.from(launch))

        XCTAssertEqual(LaunchConfig.from(launch), TestConfig.resolved())
        XCTAssertTrue(Set(appsFlyer.calls).isSubset(of: [.register, .isStopped]))
    }

    // MARK: - Config and conversion data

    func testCachedConversionFlushedWithEcidWhenFlagEnabled() {
        runtime.setIdentityRegistered(true)
        runtime.setIdentity(ecid: "ecid-1")
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())
        XCTAssertTrue(adobe.actions.isEmpty)

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertEqual(attributionActions.first?["appsflyer.ecid"], "ecid-1")
    }

    func testCachedConversionFlushedWithoutEcidWhenIdentityStateUnreadable() {
        runtime = TestableExtensionRuntime()
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertNil(attributionActions.first?["appsflyer.ecid"])
        XCTAssertTrue(adobe.scheduledDelays.isEmpty)
    }

    func testCachedConversionDroppedWhenFlagDisabled() {
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())
        bridge.onConfiguration(TestConfig.resolved(trackAttribution: false))
        bridge.onConfiguration(TestConfig.resolved(trackAttribution: true))

        XCTAssertTrue(adobe.actions.isEmpty)
    }

    func testCachedConversionDroppedWhenFlagMissing() {
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())
        bridge.onConfiguration(LaunchConfig.from([AppsFlyerConstants.AF_IAE_SETTINGS: "all"]))

        XCTAssertTrue(adobe.actions.isEmpty)
    }

    func testConversionForwardedWhenFlagEnabled() {
        attach()
        bridge.onConversionDataReady(data: conversion())

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertEqual(adobe.edgeEvents.map(\.action), [attribution])
        XCTAssertEqual(runtime.createdSharedStates.count, 1)
    }

    func testConversionIgnoredWhenFlagDisabled() {
        attach(config: TestConfig.resolved(trackAttribution: false))
        bridge.onConversionDataReady(data: conversion())

        XCTAssertTrue(adobe.actions.isEmpty)
        XCTAssertTrue(adobe.edgeEvents.isEmpty)
        XCTAssertTrue(runtime.createdSharedStates.isEmpty)
    }

    func testOnlyLatestCachedResultIsSent() {
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion(["campaign": "old"]))
        bridge.onConversionDataReady(data: conversion(["campaign": "new"]))
        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(attributionActions.map { $0["appsflyer.campaign"] }, ["new"])

        let other = AdobeAppsFlyerBridge(appsFlyer: FakeAppsFlyerGateway(), adobe: adobe)
        other.attach(TestableExtensionRuntime())
        other.onConversionDataReady(data: conversion(["campaign": "failed later"]))
        other.onConversionDataFailed(error: TestError())
        other.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(attributionActions.count, 1, "a failure clears the cached success")
    }

    func testConversionFailureOnlyLogged() {
        attach()
        bridge.onConversionDataFailed(error: TestError())

        XCTAssertTrue(adobe.actions.isEmpty)
        XCTAssertTrue(adobe.edgeEvents.isEmpty)
        XCTAssertTrue(runtime.createdSharedStates.isEmpty)
        XCTAssertTrue(logs.contains { $0.level == .error && $0.message.contains("Conversion data failed") })
    }

    func testNotFirstLaunchNotForwarded() {
        attach()
        bridge.onConversionDataReady(data: TestConfig.laterLaunchConversion)

        XCTAssertTrue(adobe.actions.isEmpty)
        XCTAssertTrue(runtime.createdSharedStates.isEmpty)
    }

    func testFirstLaunchPayloadShape() {
        runtime.setIdentityRegistered(true)
        runtime.setIdentity(ecid: "ecid-1")
        attach()

        bridge.onConversionDataReady(data: conversion())

        let shared = runtime.createdSharedStates.first ?? nil
        XCTAssertNil(shared?["is_first_launch"])
        XCTAssertEqual(shared?["appsflyer_id"] as? String, "test-af-uid")
        XCTAssertEqual(shared?["sdk_version"] as? String, "7.1.0-test")
        XCTAssertEqual(shared?["media_source"] as? String, "test_source")
        XCTAssertEqual(shared?["campaign"] as? String, "test_campaign")
        XCTAssertNil(shared?["ecid"])

        let expectedContext: [String: String] = [
            "appsflyer.is_first_launch": "1",
            "appsflyer.af_status": "Non-organic",
            "appsflyer.media_source": "test_source",
            "appsflyer.campaign": "test_campaign",
            "appsflyer.appsflyer_id": "test-af-uid",
            "appsflyer.ecid": "ecid-1",
        ]
        XCTAssertEqual(attributionActions, [expectedContext])
        XCTAssertEqual(adobe.edgeEvents.count, 1)
        XCTAssertEqual(adobe.edgeEvents.first?.action, attribution)
        XCTAssertEqual(adobe.edgeEvents.first?.xdm as? [String: String], expectedContext)
    }

    func testOrganicMediaSourceAddedToSharedStateOnly() {
        attach()
        var organic = conversion()
        organic["media_source"] = nil
        bridge.onConversionDataReady(data: organic)

        XCTAssertEqual((runtime.createdSharedStates.first ?? nil)?["media_source"] as? String, "organic")
        XCTAssertNil(attributionActions.first?["appsflyer.media_source"])
    }

    func testMalformedFirstLaunchFlagIsSafe() {
        attach()
        for flag: Any? in ["true", NSNull(), 1, nil] {
            var data = conversion()
            data["is_first_launch"] = flag
            bridge.onConversionDataReady(data: data)
        }

        XCTAssertTrue(adobe.actions.isEmpty)
    }

    func testLatestConfigValueWins() {
        attach()
        bridge.onConfiguration(TestConfig.resolved(trackAttribution: false, setting: InAppEventSetting.none))

        bridge.onConversionDataReady(data: conversion())
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertTrue(adobe.actions.isEmpty)
        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testEmptyConfigDoesNotResolve() {
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
        bridge.onConfiguration(LaunchConfig.from([:]))
        XCTAssertTrue(adobe.actions.isEmpty)

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testConfigWithoutAppsFlyerKeysDoesNotResolve() {
        attach(config: nil)
        bridge.onConversionDataReady(data: conversion())
        bridge.onConfiguration(LaunchConfig.from(["global.privacy": "optedout"]))
        XCTAssertTrue(adobe.actions.isEmpty)

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(attributionActions.count, 1)
    }

    func testBoolValuesStringifiedInContextData() {
        attach()
        bridge.onConversionDataReady(data: conversion(["is_retargeting": NSNumber(value: false), "count": 3]))

        XCTAssertEqual(attributionActions.first?["appsflyer.is_first_launch"], "1")
        XCTAssertEqual(attributionActions.first?["appsflyer.is_retargeting"], "0")
        XCTAssertEqual(attributionActions.first?["appsflyer.count"], "3")
    }

    // MARK: - ECID wait

    func testEcidReadFromIdentitySharedState() {
        runtime.setIdentityRegistered(true)
        runtime.setIdentity(ecid: "ecid-1")
        attach()

        bridge.onConversionDataReady(data: conversion())

        XCTAssertEqual(attributionActions.first?["appsflyer.ecid"], "ecid-1")
        XCTAssertTrue(adobe.scheduledDelays.isEmpty)
    }

    func testAttributionWaitsForIdentityEcid() {
        runtime.setIdentityRegistered(true)
        runtime.setIdentity(ecid: nil)
        attach()

        bridge.onConversionDataReady(data: conversion())

        XCTAssertTrue(adobe.actions.isEmpty)
        XCTAssertTrue(runtime.createdSharedStates.isEmpty)
        XCTAssertEqual(adobe.scheduledDelays, [5])
    }

    func testEcidAddedOnceIdentityStateHasIt() {
        runtime.setIdentityRegistered(true)
        runtime.setIdentity(ecid: "")
        attach()
        bridge.onConversionDataReady(data: conversion())
        bridge.onIdentityState()
        XCTAssertTrue(adobe.actions.isEmpty, "an empty ECID is no ECID")

        runtime.setIdentity(ecid: "ecid-2")
        bridge.onIdentityState()
        adobe.runScheduledTasks()

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertEqual(attributionActions.first?["appsflyer.ecid"], "ecid-2")
    }

    func testAttributionSentWithoutEcidAfterWaitLimit() {
        runtime.setIdentityRegistered(true)
        attach()
        bridge.onConversionDataReady(data: conversion())

        adobe.runScheduledTasks()
        bridge.onIdentityState()

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertNil(attributionActions.first?["appsflyer.ecid"])
    }

    func testAttributionNotDelayedWithoutIdentityExtension() {
        runtime.setIdentityRegistered(false)
        attach()

        bridge.onConversionDataReady(data: conversion())

        XCTAssertEqual(attributionActions.count, 1)
        XCTAssertTrue(adobe.scheduledDelays.isEmpty)
    }

    func testEcidSetWhileWaitIsStoredSentAtOnce() {
        let racing = EcidAppearsRuntime()
        racing.setIdentityRegistered(true)
        runtime = racing
        attach()

        bridge.onConversionDataReady(data: conversion())
        XCTAssertEqual(attributionActions.first?["appsflyer.ecid"], "late-ecid")

        adobe.runScheduledTasks()
        XCTAssertEqual(attributionActions.count, 1)
    }

    func testAttributionWaitingForEcidDroppedOnDetach() {
        runtime.setIdentityRegistered(true)
        attach()
        bridge.onConversionDataReady(data: conversion())
        bridge.detach(runtime)

        runtime.setIdentity(ecid: "ecid-1")
        bridge.onIdentityState()
        adobe.runScheduledTasks()

        XCTAssertTrue(adobe.actions.isEmpty)
    }

    func testLatestAttributionWinsWhileWaitingForEcid() {
        runtime.setIdentityRegistered(true)
        attach()
        bridge.onConversionDataReady(data: conversion(["campaign": "first"]))
        bridge.onConversionDataReady(data: conversion(["campaign": "second"]))

        adobe.runScheduledTasks()

        XCTAssertEqual(attributionActions.map { $0["appsflyer.campaign"] }, ["second"])
    }

    func testAttributionSentAtOnceReplacesWaitingOne() {
        runtime.setIdentityRegistered(true)
        attach()
        bridge.onConversionDataReady(data: conversion(["campaign": "first"]))
        runtime.setIdentity(ecid: "ecid-1")
        bridge.onConversionDataReady(data: conversion(["campaign": "second"]))

        bridge.onIdentityState()
        adobe.runScheduledTasks()

        XCTAssertEqual(attributionActions.map { $0["appsflyer.campaign"] }, ["second"])
    }

    func testStaleEcidTimerDoesNotSendNewerAttribution() {
        runtime.setIdentityRegistered(true)
        attach()
        bridge.onConversionDataReady(data: conversion(["campaign": "first"]))
        bridge.onConversionDataReady(data: conversion(["campaign": "second"]))

        adobe.runOldestScheduledTask()
        XCTAssertTrue(attributionActions.isEmpty, "The timer of the replaced wait must not send the newer attribution")

        adobe.runScheduledTasks()
        XCTAssertEqual(attributionActions.map { $0["appsflyer.campaign"] }, ["second"])
    }

    // MARK: - Deep link

    func testDeepLinkFoundAlwaysForwarded() {
        attach(config: TestConfig.resolved(trackAttribution: false, setting: InAppEventSetting.none))

        bridge.onDeepLink(status: .found, clickEvent: ["deep_link_value": "shoes", "campaign": "c1"], error: nil)

        let expected = ["appsflyer.af_engagement_deep_link_value": "shoes", "appsflyer.af_engagement_campaign": "c1"]
        XCTAssertEqual(adobe.actions.map(\.action), [engagement])
        XCTAssertEqual(adobe.actions.first?.contextData, expected)
        XCTAssertEqual(adobe.edgeEvents.first?.action, engagement)
        XCTAssertEqual(adobe.edgeEvents.first?.xdm as? [String: String], expected)
        XCTAssertTrue(runtime.createdSharedStates.isEmpty)
    }

    func testDeepLinkForwardedBeforeConfiguration() {
        attach(config: nil)

        bridge.onDeepLink(status: .found, clickEvent: ["deep_link_value": "shoes"], error: nil)

        XCTAssertEqual(adobe.actions.map(\.action), [engagement])
    }

    func testDeepLinkFoundWithoutClickEventForwardedEmpty() {
        attach()

        bridge.onDeepLink(status: .found, clickEvent: nil, error: nil)

        XCTAssertEqual(adobe.actions.map(\.action), [engagement])
        XCTAssertEqual(adobe.actions.first?.contextData, [:])
    }

    func testDeepLinkNotFoundOrErrorForwardedEmpty() {
        attach()

        bridge.onDeepLink(status: .notFound, clickEvent: nil, error: nil)
        bridge.onDeepLink(status: .failure, clickEvent: ["ignored": "x"], error: TestError())

        XCTAssertEqual(adobe.actions.map(\.action), [engagement, engagement])
        XCTAssertEqual(adobe.actions.map(\.contextData), [[:], [:]])
        XCTAssertEqual(adobe.edgeEvents.count, 2)
        XCTAssertTrue(runtime.createdSharedStates.isEmpty)
    }

    func testDeepLinkDeferredFlagAddedToEngagement() {
        attach()

        bridge.onDeepLink(status: .found, clickEvent: ["deep_link_value": "shoes"], error: nil, isDeferred: true)
        bridge.onDeepLink(status: .found, clickEvent: ["deep_link_value": "shoes"], error: nil, isDeferred: false)

        XCTAssertEqual(adobe.actions.map { $0.contextData["appsflyer.af_engagement_is_deferred"] }, ["1", "0"])
        XCTAssertEqual(adobe.edgeEvents.map { ($0.xdm as? [String: String])?["appsflyer.af_engagement_is_deferred"] }, ["1", "0"])
    }

    func testDeepLinkDeferredFlagInClickEventKept() {
        attach()

        bridge.onDeepLink(status: .found, clickEvent: ["is_deferred": "true"], error: nil, isDeferred: false)

        XCTAssertEqual(adobe.actions.first?.contextData, ["appsflyer.af_engagement_is_deferred": "true"])
    }

    func testDeepLinkDeferredFlagNotAddedWithoutResult() {
        attach()

        bridge.onDeepLink(status: .notFound, clickEvent: nil, error: nil, isDeferred: true)
        bridge.onDeepLink(status: .found, clickEvent: nil, error: nil, isDeferred: true)

        XCTAssertEqual(adobe.actions.map(\.contextData), [[:], [:]])
    }

    // MARK: - Adobe events

    func testAnalyticsActionForwarded() {
        attach(config: TestConfig.resolved(setting: InAppEventSetting.actions))

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase", contextData: ["sku": "a1", "revenue": "9.99", "currency": "EUR"]))
        bridge.onAdobeEvent(TestEvents.analytics(state: "home"))

        XCTAssertEqual(reporter.eventNames, ["purchase"])
        let values = reporter.events.first?.values
        XCTAssertEqual(values?["sku"] as? String, "a1")
        XCTAssertEqual(values?["af_revenue"] as? String, "9.99")
        XCTAssertEqual(values?["af_currency"] as? String, "EUR")
    }

    func testAnalyticsStateForwarded() {
        attach(config: TestConfig.resolved(setting: InAppEventSetting.states))

        bridge.onAdobeEvent(TestEvents.analytics(state: "home", contextData: ["section": "top"]))
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))

        XCTAssertEqual(reporter.eventNames, ["home"])
        XCTAssertEqual(reporter.events.first?.values?["section"] as? String, "top")
    }

    func testAnalyticsActionWinsOverStateWithAll() {
        attach(config: TestConfig.resolved(setting: InAppEventSetting.all))

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase", state: "checkout"))

        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testSettingNoneBlocksAllEvents() {
        attach(config: TestConfig.resolved(setting: InAppEventSetting.none))

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
        bridge.onAdobeEvent(TestEvents.analytics(state: "home"))
        bridge.onAdobeEvent(TestEvents.edge(name: "edge"))

        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testEdgeEventNameResolution() {
        attach()

        bridge.onAdobeEvent(TestEvents.edge(name: "Adobe name", xdm: ["eventName": "xdm name", "a": 1]))
        bridge.onAdobeEvent(TestEvents.edge(name: "Adobe name", xdm: ["a": 1]))
        bridge.onAdobeEvent(TestEvents.edge(name: "Adobe name", xdm: ["a": 1], data: ["eventName": "data name"]))

        XCTAssertEqual(reporter.eventNames, ["xdm name", "Adobe name", "Adobe name"])
        XCTAssertNil(reporter.events.first?.values?["eventName"])
    }

    func testEdgeEventsPassForEverySettingExceptNone() {
        for setting in [InAppEventSetting.all, .actions, .states, InAppEventSetting.none] {
            setUp()
            attach(config: TestConfig.resolved(setting: setting))
            bridge.onAdobeEvent(TestEvents.edge(name: "edge"))
            XCTAssertEqual(reporter.eventNames, setting == InAppEventSetting.none ? [] : ["edge"], setting.rawValue)
        }
    }

    func testEdgeXdmAndDataFlattened() {
        attach()

        bridge.onAdobeEvent(TestEvents.edge(xdm: ["eventName": "view", "a": 1, "k": "xdm"], data: ["b": 2, "k": "data"]))

        let values = reporter.events.first?.values
        XCTAssertEqual(Set(values?.keys ?? [:].keys), ["a", "b", "k"])
        XCTAssertEqual(values?["k"] as? String, "data")
    }

    func testRevenueAndCurrencyMapped() {
        attach()

        bridge.onAdobeEvent(TestEvents.analytics(action: "buy", contextData: ["revenue": 10, "currency": "EUR"]))
        bridge.onAdobeEvent(TestEvents.edge(name: "edge buy", xdm: ["revenue": 2.5, "currency": "USD"], data: ["revenue": "3"]))

        let analytics = reporter.events[0].values
        XCTAssertEqual(analytics?["af_revenue"] as? String, "10")
        XCTAssertEqual(analytics?["af_currency"] as? String, "EUR")
        XCTAssertNotNil(analytics?["revenue"])
        XCTAssertNotNil(analytics?["currency"])

        let edge = reporter.events[1].values
        XCTAssertEqual(edge?["af_revenue"] as? String, "3", "data wins over xdm")
        XCTAssertEqual(edge?["af_currency"] as? String, "USD")
        XCTAssertNil(edge?["revenue"])
        XCTAssertNil(edge?["currency"])
    }

    func testOwnEventsNotLoopedBack() {
        attach()

        bridge.onAdobeEvent(TestEvents.analytics(action: attribution))
        bridge.onAdobeEvent(TestEvents.analytics(action: engagement))
        bridge.onAdobeEvent(TestEvents.edge(name: "AEP Request Event", xdm: ["action": engagement]))
        bridge.onAdobeEvent(TestEvents.edge(name: "AEP Request Event", xdm: ["a": 1], data: ["action": attribution]))

        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testOwnActionWithStateNotLoopedBack() {
        attach(config: TestConfig.resolved(setting: InAppEventSetting.states))

        bridge.onAdobeEvent(TestEvents.analytics(action: attribution, state: "home"))

        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testEdgeBridgeCopiesOfTrackCallsNotForwarded() {
        attach()

        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
        bridge.onAdobeEvent(TestEvents.edge(name: "Analytics track", xdm: ["eventType": "analytics.track"],
                                            data: ["__adobe": ["analytics": ["linkName": "purchase"]]]))

        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testEdgeBridgeCopiesNotForwardedForStatesSetting() {
        attach(config: TestConfig.resolved(setting: InAppEventSetting.states))

        bridge.onAdobeEvent(TestEvents.analytics(state: "home"))
        bridge.onAdobeEvent(TestEvents.edge(name: "Analytics track", data: ["__adobe": ["analytics": ["pageName": "home"]]]))

        XCTAssertEqual(reporter.eventNames, ["home"])
    }

    func testEventsBeforeConfigFlushedInOrder() {
        attach(config: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "one"))
        bridge.onAdobeEvent(TestEvents.edge(name: "two"))
        bridge.onAdobeEvent(TestEvents.analytics(state: "three"))
        XCTAssertTrue(reporter.events.isEmpty)

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(reporter.eventNames, ["one", "two", "three"])
    }

    func testEventQueueCapsAt100() {
        attach(config: nil)
        for index in 0..<101 { bridge.onAdobeEvent(TestEvents.analytics(action: "event\(index)")) }

        bridge.onConfiguration(TestConfig.resolved())

        XCTAssertEqual(reporter.eventNames, (0..<100).map { "event\($0)" })
    }

    func testDeepLinkWithoutDataLogsStatusAndError() {
        attach()
        let error = NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "timeout"])
        bridge.onDeepLink(status: .found, clickEvent: nil, error: nil)
        bridge.onDeepLink(status: .notFound, clickEvent: nil, error: nil)
        bridge.onDeepLink(status: .failure, clickEvent: nil, error: error)
        bridge.onDeepLink(status: .found, clickEvent: ["a": "b"], error: nil)

        let lines = logs.filter { $0.message.hasPrefix("Deep link status") }
        XCTAssertEqual(lines.map(\.message), [
            "Deep link status: found, error: none. Adobe gets empty deep link data",
            "Deep link status: notFound, error: none. Adobe gets empty deep link data",
            "Deep link status: failure, error: timeout. Adobe gets empty deep link data",
        ])
        XCTAssertEqual(lines.map(\.level), [.debug, .debug, .error])
    }

    func testEachDroppedEventWarnsWithItsName() {
        attach(config: nil)
        for index in 0..<100 { bridge.onAdobeEvent(TestEvents.analytics(action: "event\(index)")) }
        bridge.onAdobeEvent(TestEvents.analytics(action: "dropped1"))
        bridge.onAdobeEvent(TestEvents.edge(name: "Dropped Edge"))
        bridge.onAdobeEvent(TestEvents.analytics(action: "dropped3"))

        let warnings = logs.filter { $0.level == .warning }.map(\.message)
        XCTAssertEqual(warnings, ["100 events wait for the configuration, dropping Analytics Track",
                                  "100 events wait for the configuration, dropping Dropped Edge",
                                  "100 events wait for the configuration, dropping Analytics Track"])
    }

    func testQueueAcceptsEventsAgainAfterConfiguration() {
        attach(config: nil)
        for index in 0..<101 { bridge.onAdobeEvent(TestEvents.analytics(action: "event\(index)")) }
        bridge.onConfiguration(TestConfig.resolved())
        bridge.onAdobeEvent(TestEvents.analytics(action: "after"))

        XCTAssertEqual(reporter.eventNames.last, "after")
        XCTAssertEqual(logs.filter { $0.level == .warning }.count, 1)
    }

    func testKeptEventsDroppedWhenSettingNone() {
        attach(config: nil)
        bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
        bridge.onConfiguration(TestConfig.resolved(setting: InAppEventSetting.none))
        bridge.onConfiguration(TestConfig.resolved(setting: InAppEventSetting.all))

        XCTAssertTrue(reporter.events.isEmpty)
    }

    func testMissingOrUnknownSettingActsAsNone() {
        for config in [LaunchConfig.from([AppsFlyerConstants.AF_TRACK_ATTR_KEY: true]),
                       LaunchConfig.from(TestConfig.launch(setting: "ALL")),
                       LaunchConfig.from(TestConfig.launch(setting: "everything"))] {
            setUp()
            attach(config: config)
            bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
            bridge.onAdobeEvent(TestEvents.edge(name: "edge"))
            XCTAssertTrue(reporter.events.isEmpty, "\(String(describing: config))")
        }
    }

    func testEmptyEventNameDropped() {
        attach()

        bridge.onAdobeEvent(TestEvents.analytics(action: ""))
        bridge.onAdobeEvent(TestEvents.edge(name: "named", xdm: ["eventName": ""]))
        bridge.onAdobeEvent(TestEvents.edge(name: ""))

        XCTAssertTrue(reporter.events.isEmpty)
    }

    // MARK: - Threads

    func testCallbacksFromSeveralThreadsKeepOneResult() {
        for _ in 0..<20 {
            setUp()
            bridge.attach(runtime)
            let eventCount = 50
            DispatchQueue.concurrentPerform(iterations: eventCount + 3) { index in
                switch index {
                case 0: bridge.onConfiguration(TestConfig.resolved())
                case 1: bridge.onConversionDataReady(data: conversion())
                case 2: bridge.onIdentityState()
                default: bridge.onAdobeEvent(TestEvents.analytics(action: "event\(index)"))
                }
            }
            XCTAssertEqual(attributionActions.count, 1)
            XCTAssertEqual(Set(reporter.eventNames), Set((3..<eventCount + 3).map { "event\($0)" }))
            XCTAssertEqual(reporter.events.count, eventCount)
        }
    }

    func testGatewayCalledOutsideLock() {
        let done = expectation(description: "no deadlock")
        DispatchQueue.global().async { [self] in
            // Each fake calls back into the bridge while the bridge calls it. A call under the lock would deadlock.
            appsFlyer.onRegister = { [unowned self] in self.bridge.onIdentityState() }
            adobe.onOutput = { [unowned self] in self.bridge.onIdentityState() }
            reporter.onReport = { [unowned self] in self.bridge.onConversionDataFailed(error: TestError()) }
            attach()
            bridge.onConversionDataReady(data: conversion())
            bridge.onDeepLink(status: .found, clickEvent: ["a": "b"], error: nil)
            bridge.onAdobeEvent(TestEvents.analytics(action: "purchase"))
            done.fulfill()
        }
        wait(for: [done], timeout: 5)
        XCTAssertEqual(reporter.eventNames, ["purchase"])
        XCTAssertEqual(attributionActions.count, 1)
    }
}
