//
//  AdobeAppsFlyerBridge.swift
//  AppsFlyerAdobeExtension
//

import AEPCore
import AppsFlyerLib
import Foundation

/// Connects the AppsFlyer SDK and Adobe for the whole process.
///
/// The host app owns the AppsFlyer SDK: it sets the keys, the delegates, and calls `start()`.
/// The bridge only registers as an adapter listener, sends AppsFlyer results to Adobe,
/// and reports Adobe events to AppsFlyer.
///
/// Threads: all state is read and written under `lock`. The bridge never calls the SDK,
/// Adobe, or the logger while it holds the lock, so callbacks can come back from any thread.
final class AdobeAppsFlyerBridge: NSObject, AdapterListener {
    static let maxPendingEvents = 100
    static let ecidWaitSeconds: TimeInterval = 5

    private let appsFlyer: AppsFlyerGateway
    private let adobe: AdobeGateway
    private let lock = NSLock()

    private var runtime: ExtensionRuntime?
    private var reporter: AdapterReporter?
    private var pluginInfoReported = false
    private var config: LaunchConfig?
    private var pendingConversion: [String: Any]?
    private var ecidWait: (token: UUID, data: [String: Any])?
    private var pendingEvents: [Event] = []

    init(appsFlyer: AppsFlyerGateway, adobe: AdobeGateway) {
        self.appsFlyer = appsFlyer
        self.adobe = adobe
        super.init()
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    // MARK: - Adobe extension lifecycle

    func attach(_ runtime: ExtensionRuntime) {
        let wasAttached: Bool = locked {
            let attached = self.runtime != nil
            self.runtime = runtime
            return attached
        }
        if wasAttached {
            AppsFlyerAdobeExtensionLogger.debug("Bridge already connected to AppsFlyer")
            return
        }
        register(isRetry: false)
    }

    func detach(_ runtime: ExtensionRuntime) {
        let detached: Bool = locked {
            // Adobe's runtime is a class, so the identity check compares the same instance.
            guard let current = self.runtime, (current as AnyObject) === (runtime as AnyObject) else { return false }
            self.runtime = nil
            reporter = nil
            config = nil
            pendingConversion = nil
            ecidWait = nil
            pendingEvents = []
            return true
        }
        guard detached else { return }
        appsFlyer.unregisterAdapterListener(self)
        AppsFlyerAdobeExtensionLogger.debug("Bridge disconnected from AppsFlyer")
    }

    private typealias ConfigurationSnapshot = (runtime: ExtensionRuntime, conversion: [String: Any]?,
                                               events: [Event], reporter: AdapterReporter?)

    func onConfiguration(_ newConfig: LaunchConfig?) {
        retryRegistration()
        guard let newConfig = newConfig else { return }
        let snapshot: ConfigurationSnapshot? = locked {
            guard let runtime = runtime else { return nil }
            config = newConfig
            let conversion = pendingConversion
            let events = pendingEvents
            pendingConversion = nil
            pendingEvents = []
            return (runtime, conversion, events, reporter)
        }
        guard let state = snapshot else { return }
        if let conversion = state.conversion {
            if newConfig.trackAttribution {
                forwardAttribution(conversion, runtime: state.runtime)
            } else {
                AppsFlyerAdobeExtensionLogger.debug("Attribution tracking is off. Cached conversion data dropped")
            }
        }
        for event in state.events {
            reportToAppsFlyer(event, setting: newConfig.eventSetting, reporter: state.reporter)
        }
    }

    func onAdobeEvent(_ event: Event) {
        retryRegistration()
        enum Next { case drop, queued, queueFull, report(LaunchConfig, AdapterReporter?) }
        let next: Next = locked {
            guard runtime != nil else { return .drop }
            guard let config = config else {
                guard pendingEvents.count < Self.maxPendingEvents else { return .queueFull }
                pendingEvents.append(event)
                return .queued
            }
            return .report(config, reporter)
        }
        switch next {
        case .drop, .queued:
            return
        case .queueFull:
            AppsFlyerAdobeExtensionLogger.warning("\(Self.maxPendingEvents) events wait for the configuration, dropping \(event.name)")
        case let .report(config, reporter):
            reportToAppsFlyer(event, setting: config.eventSetting, reporter: reporter)
        }
    }

    // MARK: - AppsFlyer SDK callbacks

    func onConversionDataReady(data: [String: Any]) {
        let snapshot: (runtime: ExtensionRuntime, config: LaunchConfig)? = locked {
            guard let runtime = runtime else { return nil }
            guard let config = config else {
                pendingConversion = data
                return nil
            }
            return (runtime, config)
        }
        guard let state = snapshot else { return }
        guard state.config.trackAttribution else {
            AppsFlyerAdobeExtensionLogger.debug("Attribution tracking is off. Conversion data not sent to Adobe")
            return
        }
        forwardAttribution(data, runtime: state.runtime)
    }

    func onConversionDataFailed(error: Error) {
        locked { pendingConversion = nil }
        AppsFlyerAdobeExtensionLogger.error("Conversion data failed: \(error.localizedDescription)")
    }

    func onDeepLinkResolved(result: DeepLinkResult) {
        onDeepLink(status: result.status, clickEvent: result.deepLink?.clickEvent,
                   error: result.error, isDeferred: result.deepLink?.isDeferred)
    }

    func onDeepLink(status: DeepLinkResultStatus, clickEvent: [String: Any]?, error: Error?, isDeferred: Bool? = nil) {
        guard locked({ runtime != nil }) else { return }
        var payload = status == .found ? clickEvent : nil
        // The SDK keeps the deferred flag out of the click event. Adobe gets it as af_engagement_is_deferred.
        if let isDeferred = isDeferred, payload != nil, payload?[AppsFlyerConstants.IS_DEFERRED] == nil {
            payload?[AppsFlyerConstants.IS_DEFERRED] = isDeferred
        }
        if payload == nil {
            let message = "Deep link status: \(Self.name(of: status)), error: \(error?.localizedDescription ?? "none"). Adobe gets empty deep link data"
            if status == .failure {
                AppsFlyerAdobeExtensionLogger.error(message)
            } else {
                AppsFlyerAdobeExtensionLogger.debug(message)
            }
        }
        sendToAdobe(AppsFlyerConstants.APPSFLYER_ENGAGEMENT_DATA, contextData: PayloadMapping.prefixedAsEngagement(payload))
    }

    private static func name(of status: DeepLinkResultStatus) -> String {
        switch status {
        case .found: return "found"
        case .notFound: return "notFound"
        case .failure: return "failure"
        @unknown default: return "unknown"
        }
    }

    // MARK: - Identity (ECID)

    /// Adobe calls this when a shared state of Identity changes.
    func onIdentityState() {
        guard let runtime = locked({ ecidWait == nil ? nil : self.runtime }) else { return }
        guard let ecid = readEcid(runtime) else { return }
        guard let data = takeEcidWait(token: nil, runtime: runtime) else { return }
        sendAttribution(data, ecid: ecid, runtime: runtime)
    }

    private func onEcidWaitExpired(token: UUID) {
        guard let runtime = locked({ self.runtime }),
              let data = takeEcidWait(token: token, runtime: runtime) else { return }
        let ecid = readEcid(runtime)
        if ecid == nil {
            AppsFlyerAdobeExtensionLogger.debug("No ECID after \(Self.ecidWaitSeconds) seconds. Attribution sent without ECID")
        }
        sendAttribution(data, ecid: ecid, runtime: runtime)
    }

    /// Takes the waiting attribution. A nil token takes any wait; a token takes only its own wait.
    private func takeEcidWait(token: UUID?, runtime: ExtensionRuntime) -> [String: Any]? {
        locked {
            guard let wait = ecidWait, isAttached(runtime), token == nil || token == wait.token else { return nil }
            ecidWait = nil
            return wait.data
        }
    }

    /// A newer attribution sent at once replaces an older one that waits for the ECID.
    private func dropEcidWait(_ runtime: ExtensionRuntime) {
        locked { if isAttached(runtime) { ecidWait = nil } }
    }

    private func readEcid(_ runtime: ExtensionRuntime) -> String? {
        let identity = runtime.getSharedState(extensionName: AppsFlyerConstants.IDENTITY_OWNER, event: nil,
                                              barrier: false, resolution: .any)
        guard let ecid = identity?.value?[AppsFlyerConstants.ECID_KEY] as? String, !ecid.isEmpty else { return nil }
        return ecid
    }

    private func isIdentityRegistered(_ runtime: ExtensionRuntime) -> Bool {
        let hub = runtime.getSharedState(extensionName: AppsFlyerConstants.EVENT_HUB_OWNER, event: nil,
                                         barrier: false, resolution: .any)
        let extensions = hub?.value?[AppsFlyerConstants.EXTENSIONS_KEY] as? [String: Any]
        return extensions?[AppsFlyerConstants.IDENTITY_OWNER] != nil
    }

    // MARK: - Attribution

    private func forwardAttribution(_ data: [String: Any], runtime: ExtensionRuntime) {
        guard isFirstLaunch(data) else {
            AppsFlyerAdobeExtensionLogger.debug("Not the first launch. Conversion data not sent to Adobe")
            return
        }
        if let ecid = readEcid(runtime) {
            dropEcidWait(runtime)
            sendAttribution(data, ecid: ecid, runtime: runtime)
            return
        }
        guard isIdentityRegistered(runtime) else {
            dropEcidWait(runtime)
            sendAttribution(data, ecid: nil, runtime: runtime)
            return
        }
        // Identity is registered but has no ECID yet. Wait for it for a short time.
        let token = UUID()
        let waiting: Bool = locked {
            guard isAttached(runtime) else { return false }
            ecidWait = (token, data)
            return true
        }
        guard waiting else { return }
        adobe.schedule(after: Self.ecidWaitSeconds) { [weak self] in self?.onEcidWaitExpired(token: token) }
        // The ECID can arrive between the first read and the start of the wait. Read it again.
        onIdentityState()
    }

    // Only a real Boolean true counts. "true", 1, or NSNull do not.
    private func isFirstLaunch(_ data: [String: Any]) -> Bool {
        guard let flag = data[AppsFlyerConstants.IS_FIRST_LAUNCH] as? NSNumber,
              CFGetTypeID(flag) == CFBooleanGetTypeID() else { return false }
        return flag.boolValue
    }

    private func sendAttribution(_ data: [String: Any], ecid: String?, runtime: ExtensionRuntime) {
        guard locked({ isAttached(runtime) }) else { return }
        let appsFlyerID = appsFlyer.appsFlyerUID

        var sharedState = data
        sharedState[AppsFlyerConstants.IS_FIRST_LAUNCH] = nil
        if !appsFlyerID.isEmpty { sharedState[AppsFlyerConstants.APPSFLYER_ID] = appsFlyerID }
        sharedState[AppsFlyerConstants.SDK_VERSION] = appsFlyer.sdkVersion
        if sharedState[AppsFlyerConstants.MEDIA_SOURCE] == nil {
            sharedState[AppsFlyerConstants.MEDIA_SOURCE] = AppsFlyerConstants.ORGANIC
        }
        runtime.createSharedState(data: sharedState, event: nil)

        var context = data
        if !appsFlyerID.isEmpty { context[AppsFlyerConstants.APPSFLYER_ID] = appsFlyerID }
        if let ecid = ecid { context[AppsFlyerConstants.ECID] = ecid }
        sendToAdobe(AppsFlyerConstants.APPSFLYER_ATTRIBUTION_DATA, contextData: PayloadMapping.prefixedWithAppsflyerDot(context))
    }

    private func sendToAdobe(_ action: String, contextData: [String: String]) {
        adobe.trackAction(action, contextData: contextData)
        adobe.sendEdgeEvent(action, xdm: contextData)
    }

    // MARK: - Registration

    private func register(isRetry: Bool) {
        let newReporter = appsFlyer.registerAdapterListener(self)
        enum Outcome { case late, failed, registered(reportPluginInfo: Bool) }
        let outcome: Outcome = locked {
            guard runtime != nil else { return .late }
            guard let newReporter = newReporter else { return .failed }
            reporter = newReporter
            let first = !pluginInfoReported
            pluginInfoReported = true
            return .registered(reportPluginInfo: first)
        }
        switch outcome {
        case .late:
            // The extension was unregistered while this registration ran.
            appsFlyer.unregisterAdapterListener(self)
        case .failed:
            let message = "AppsFlyer SDK returned no adapter reporter. The bridge tries again on the next Adobe event or configuration update"
            if isRetry {
                AppsFlyerAdobeExtensionLogger.debug(message)
            } else {
                AppsFlyerAdobeExtensionLogger.warning(message)
            }
        case let .registered(reportPluginInfo):
            AppsFlyerAdobeExtensionLogger.debug("Bridge connected to AppsFlyer")
            if reportPluginInfo {
                newReporter?.reportPluginInfo(plugin: .adobeSwiftAEP, version: AppsFlyerConstants.EXTENSION_VERSION,
                                              additionalParams: [AppsFlyerConstants.ADOBE_VERSION_KEY: AppsFlyerConstants.ADOBE_VERSION])
            }
        }
    }

    /// Registers again when the SDK has no listener for the bridge, for example after `stop` and `start`.
    private func retryRegistration() {
        guard let hasReporter: Bool = locked({ runtime == nil ? nil : reporter != nil }) else { return }
        if appsFlyer.isStopped {
            // A stopped SDK drops its adapter listeners.
            if hasReporter { locked { reporter = nil } }
            return
        }
        if !hasReporter { register(isRetry: true) }
    }

    /// Call only inside `locked { }`: this method reads `runtime` without the lock.
    private func isAttached(_ runtime: ExtensionRuntime) -> Bool {
        guard let current = self.runtime else { return false }
        // Adobe's runtime is a class, so the identity check compares the same instance.
        return (current as AnyObject) === (runtime as AnyObject)
    }

    // MARK: - Adobe events to AppsFlyer

    private func reportToAppsFlyer(_ event: Event, setting: InAppEventSetting, reporter: AdapterReporter?) {
        guard let inAppEvent = Self.inAppEvent(from: event, setting: setting) else { return }
        guard let reporter = reporter else {
            AppsFlyerAdobeExtensionLogger.debug("Not connected to AppsFlyer. Event dropped: \(inAppEvent.name)")
            return
        }
        reporter.reportEvent(name: inAppEvent.name, values: inAppEvent.values)
    }

    static func inAppEvent(from event: Event, setting: InAppEventSetting) -> (name: String, values: [String: Any])? {
        let mapped: (name: String?, values: [String: Any])?
        switch (event.type, event.source) {
        case (EventType.genericTrack, EventSource.requestContent):
            mapped = analyticsEvent(event.data ?? [:], setting: setting)
        case (EventType.edge, EventSource.requestContent):
            mapped = edgeEvent(event, setting: setting)
        default:
            mapped = nil
        }
        guard let event = mapped, let name = event.name, !name.isEmpty else { return nil }
        return (name, event.values)
    }

    private static let ownActions: Set<String> = [AppsFlyerConstants.APPSFLYER_ATTRIBUTION_DATA,
                                                  AppsFlyerConstants.APPSFLYER_ENGAGEMENT_DATA]

    private static func analyticsEvent(_ data: [String: Any], setting: InAppEventSetting) -> (name: String?, values: [String: Any])? {
        let action = (data[AdobeEventKeys.action] as? String).flatMap { $0.isEmpty ? nil : $0 }
        // The bridge sends its own Analytics actions. Do not report them back to AppsFlyer.
        if let action = action, ownActions.contains(action) { return nil }
        let state = (data[AdobeEventKeys.state] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let name: String?
        switch setting {
        case .all: name = action ?? state
        case .actions: name = action
        case .states: name = state
        case .none: return nil
        }
        let contextData = data[AdobeEventKeys.contextData] as? [String: Any] ?? [:]
        return (name, PayloadMapping.withAfRevenueAndCurrency(contextData, keepOriginals: true))
    }

    private static func edgeEvent(_ event: Event, setting: InAppEventSetting) -> (name: String?, values: [String: Any])? {
        guard setting != InAppEventSetting.none else { return nil }
        let eventData = event.data ?? [:]
        var xdm = eventData[AdobeEventKeys.xdm] as? [String: Any] ?? [:]
        let data = eventData[AdobeEventKeys.data] as? [String: Any] ?? [:]
        // Edge Bridge copies each Analytics track call to Edge. The Analytics path reports it already.
        if (data[AdobeEventKeys.adobeInternal] as? [String: Any])?[AdobeEventKeys.analytics] != nil { return nil }
        for action in [xdm[AdobeEventKeys.action], data[AdobeEventKeys.action]] {
            if let action = action as? String, ownActions.contains(action) { return nil }
        }
        let name = xdm[AdobeEventKeys.eventName] as? String ?? event.name
        xdm[AdobeEventKeys.eventName] = nil
        let values = xdm.merging(data) { _, fromData in fromData }
        return (name, PayloadMapping.withAfRevenueAndCurrency(values, keepOriginals: false))
    }
}
