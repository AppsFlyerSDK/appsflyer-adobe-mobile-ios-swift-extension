//
//  AdobeGateway.swift
//  AppsFlyerAdobeExtension
//

import AEPCore
import AEPEdge
import Foundation

/// The Adobe output of the bridge: Analytics actions, Edge events, and a timer.
protocol AdobeGateway: AnyObject {
    func trackAction(_ action: String, contextData: [String: String])
    func sendEdgeEvent(_ action: String, xdm: [String: Any])
    func schedule(after seconds: TimeInterval, _ task: @escaping () -> Void)
}

final class DefaultAdobeGateway: AdobeGateway {
    private let queue: DispatchQueue

    init(queue: DispatchQueue = DispatchQueue(label: "com.appsflyer.adobeextension.bridge")) {
        self.queue = queue
    }

    func trackAction(_ action: String, contextData: [String: String]) {
        MobileCore.track(action: action, data: contextData)
    }

    // The action goes in data and the context in XDM.
    func sendEdgeEvent(_ action: String, xdm: [String: Any]) {
        Edge.sendEvent(experienceEvent: ExperienceEvent(xdm: xdm, data: [AdobeEventKeys.action: action]))
    }

    func schedule(after seconds: TimeInterval, _ task: @escaping () -> Void) {
        queue.asyncAfter(deadline: .now() + seconds, execute: task)
    }
}

enum AdobeEventKeys {
    static let action = "action"
    static let state = "state"
    static let contextData = "contextdata"
    static let xdm = "xdm"
    static let data = "data"
    static let eventName = "eventName"
    static let adobeInternal = "__adobe"
    static let analytics = "analytics"
}
