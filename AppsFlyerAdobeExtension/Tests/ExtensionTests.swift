//
//  ExtensionTests.swift
//  AppsFlyerAdobeExtensionTests
//

@testable import AEPCore
import XCTest
@testable import AppsFlyerAdobeAEPExtension

final class ExtensionTests: XCTestCase {
    private var appsFlyer: FakeAppsFlyerGateway!
    private var adobe: FakeAdobeGateway!
    private var runtime: TestableExtensionRuntime!
    private var savedBridge: AdobeAppsFlyerBridge!
    // The Adobe event hub keeps each registered extension. The tests keep them the same way.
    private var extensions: [AppsFlyerAdobeExtension] = []

    override func setUp() {
        super.setUp()
        appsFlyer = FakeAppsFlyerGateway()
        adobe = FakeAdobeGateway()
        runtime = TestableExtensionRuntime()
        runtime.setIdentityRegistered(false)
        savedBridge = AppsFlyerAdobeExtension.sharedBridge
        AppsFlyerAdobeExtension.sharedBridge = AdobeAppsFlyerBridge(appsFlyer: appsFlyer, adobe: adobe)
    }

    override func tearDown() {
        AppsFlyerAdobeExtension.sharedBridge = savedBridge
        extensions = []
        super.tearDown()
    }

    private var reporter: FakeAdapterReporter { appsFlyer.reporter! }

    private func registeredExtension(_ runtime: TestableExtensionRuntime? = nil) -> AppsFlyerAdobeExtension {
        let ext = AppsFlyerAdobeExtension(runtime: runtime ?? self.runtime)!
        ext.onRegistered()
        extensions.append(ext)
        return ext
    }

    func testAttachesBridgeOnRegistration() {
        _ = registeredExtension()

        XCTAssertEqual(appsFlyer.registerCount, 1)
        XCTAssertEqual(reporter.pluginInfos.count, 1)
    }

    func testForwardsAdobeEventsAfterRegistration() {
        runtime.setConfiguration(TestConfig.launch())
        _ = registeredExtension()

        runtime.simulateComingEvents(TestEvents.analytics(action: "purchase"), TestEvents.edge(name: "view"))

        XCTAssertEqual(reporter.eventNames, ["purchase", "view"])
    }

    func testForwardsOnlyConfigurationSharedState() {
        _ = registeredExtension()
        runtime.simulateComingEvents(TestEvents.analytics(action: "purchase"))
        runtime.setConfiguration(TestConfig.launch())

        runtime.simulateComingEvents(TestEvents.sharedStateChange(owner: "com.adobe.module.lifecycle"))
        XCTAssertTrue(reporter.events.isEmpty)

        runtime.simulateComingEvents(TestEvents.sharedStateChange(owner: AppsFlyerConstants.CONFIGURATION_OWNER))
        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testIdentitySharedStateSendsWaitingAttribution() {
        runtime.setIdentityRegistered(true)
        runtime.setConfiguration(TestConfig.launch())
        _ = registeredExtension()
        AppsFlyerAdobeExtension.sharedBridge.onConversionDataReady(data: TestConfig.firstLaunchConversion)
        XCTAssertTrue(adobe.actions.isEmpty)

        runtime.setIdentity(ecid: "ecid-1")
        runtime.simulateComingEvents(TestEvents.sharedStateChange(owner: AppsFlyerConstants.IDENTITY_OWNER))

        XCTAssertEqual(adobe.actions.first?.contextData["appsflyer.ecid"], "ecid-1")
    }

    func testReadsConfigurationSetBeforeRegistration() {
        runtime.setConfiguration(TestConfig.launch(trackAttribution: true, setting: "actions"))
        _ = registeredExtension()

        runtime.simulateComingEvents(TestEvents.analytics(action: "purchase"), TestEvents.analytics(state: "home"))

        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testNoConfigurationAtRegistrationResolvesNothing() {
        _ = registeredExtension()

        runtime.simulateComingEvents(TestEvents.analytics(action: "purchase"))
        XCTAssertTrue(reporter.events.isEmpty)

        runtime.setConfiguration(TestConfig.launch())
        runtime.simulateComingEvents(TestEvents.sharedStateChange(owner: AppsFlyerConstants.CONFIGURATION_OWNER))
        XCTAssertEqual(reporter.eventNames, ["purchase"])
    }

    func testInstancesShareOneProcessWideBridge() {
        let first = registeredExtension()
        let second = registeredExtension(TestableExtensionRuntime())

        XCTAssertTrue(first.bridge === second.bridge)
        XCTAssertTrue(first.bridge === AppsFlyerAdobeExtension.sharedBridge)
        XCTAssertEqual(appsFlyer.registerCount, 1)
    }

    func testDetachesBridgeOnUnregistered() {
        let ext = registeredExtension()

        ext.onUnregistered()

        XCTAssertEqual(appsFlyer.unregisterCount, 1)
    }

    func testReadyForEventAlwaysTrue() {
        let ext = registeredExtension()

        XCTAssertTrue(ext.readyForEvent(TestEvents.analytics(action: "purchase")))
        XCTAssertTrue(ext.readyForEvent(TestEvents.sharedStateChange(owner: AppsFlyerConstants.CONFIGURATION_OWNER)))
    }

    func testExtensionMetadata() {
        let ext = AppsFlyerAdobeExtension(runtime: runtime)!

        XCTAssertEqual(ext.name, "com.appsflyer.adobeextension")
        XCTAssertEqual(ext.friendlyName, "AppsFlyerAdobeExtension")
        XCTAssertEqual(AppsFlyerAdobeExtension.extensionVersion, AppsFlyerConstants.EXTENSION_VERSION)
        XCTAssertNil(ext.metadata)
    }
}
