//
//  AdobeGatewayTests.swift
//  AppsFlyerAdobeExtensionTests
//

import AEPCore
import XCTest
@testable import AppsFlyerAdobeAEPExtension

final class AdobeGatewayTests: XCTestCase {
    private static var hubStarted = false

    override func setUp() {
        super.setUp()
        guard !Self.hubStarted else { return }
        Self.hubStarted = true
        let started = expectation(description: "event hub started")
        MobileCore.registerExtensions([]) { started.fulfill() }
        wait(for: [started], timeout: 5)
    }

    func testEdgeEventCarriesActionInDataAndContextInXdm() {
        // Adobe has no API to remove a listener. A marker per run keeps listeners of earlier runs out.
        let marker = UUID().uuidString
        let payload = ["appsflyer.media_source": "src", "test.run": marker]
        let received = expectation(description: "analytics and edge events")
        received.expectedFulfillmentCount = 2
        var analytics: Event?
        var edge: Event?
        MobileCore.registerEventListener(type: EventType.genericTrack, source: EventSource.requestContent) { event in
            guard event.data?["action"] as? String == "AppsFlyer Attribution Data",
                  (event.data?["contextdata"] as? [String: String])?["test.run"] == marker else { return }
            analytics = event
            received.fulfill()
        }
        MobileCore.registerEventListener(type: EventType.edge, source: EventSource.requestContent) { event in
            guard (event.data?["data"] as? [String: Any])?["action"] as? String == "AppsFlyer Attribution Data",
                  (event.data?["xdm"] as? [String: String])?["test.run"] == marker else { return }
            edge = event
            received.fulfill()
        }

        let gateway = DefaultAdobeGateway()
        gateway.trackAction("AppsFlyer Attribution Data", contextData: payload)
        gateway.sendEdgeEvent("AppsFlyer Attribution Data", xdm: payload)
        wait(for: [received], timeout: 5)

        XCTAssertEqual(analytics?.data?["contextdata"] as? [String: String], payload)
        XCTAssertEqual(edge?.data?["xdm"] as? [String: String], payload)
        XCTAssertEqual(edge?.data?["data"] as? [String: String], ["action": "AppsFlyer Attribution Data"])
    }

    func testScheduledTaskRunsOnBridgeQueueAfterDelay() {
        let key = DispatchSpecificKey<String>()
        let queue = DispatchQueue(label: "test.bridge.queue")
        queue.setSpecific(key: key, value: "bridge")
        let gateway = DefaultAdobeGateway(queue: queue)
        let ran = expectation(description: "task ran")
        let start = Date()
        var queueName: String?
        var elapsed: TimeInterval = 0

        gateway.schedule(after: 0.2) {
            queueName = DispatchQueue.getSpecific(key: key)
            elapsed = Date().timeIntervalSince(start)
            ran.fulfill()
        }
        wait(for: [ran], timeout: 5)

        XCTAssertEqual(queueName, "bridge")
        XCTAssertGreaterThanOrEqual(elapsed, 0.2)
    }
}
