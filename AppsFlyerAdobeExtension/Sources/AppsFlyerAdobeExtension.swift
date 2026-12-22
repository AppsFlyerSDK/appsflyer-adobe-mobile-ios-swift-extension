//
//  AppsFlyerAdobeExtension.swift
//  AppsFlyerAdobeExtension
//

import AEPCore
import Foundation

/// The Adobe Experience Platform extension for AppsFlyer.
///
/// Register it with `MobileCore.registerExtensions` before you start the AppsFlyer SDK.
/// The extension does not configure or start the SDK. The host app does that.
@objc(AppsFlyerAdobeExtension)
public final class AppsFlyerAdobeExtension: NSObject, Extension {
    public let name = AppsFlyerConstants.EXTENSION_NAME
    public let friendlyName = AppsFlyerConstants.FRIENDLY_NAME
    public static let extensionVersion = AppsFlyerConstants.EXTENSION_VERSION
    public let metadata: [String: String]? = nil
    public let runtime: ExtensionRuntime

    /// One bridge for the process. The SDK keeps a weak reference to its listener, and Adobe can make
    /// more than one instance of this extension, so the bridge cannot belong to an instance.
    static var sharedBridge = AdobeAppsFlyerBridge(appsFlyer: DefaultAppsFlyerGateway(), adobe: DefaultAdobeGateway())
    let bridge: AdobeAppsFlyerBridge

    public required init?(runtime: ExtensionRuntime) {
        self.runtime = runtime
        bridge = Self.sharedBridge
        super.init()
    }

    public func onRegistered() {
        let bridge = self.bridge
        registerListener(type: EventType.hub, source: EventSource.sharedState) { [weak self] event in
            self?.onSharedStateChange(event)
        }
        registerListener(type: EventType.genericTrack, source: EventSource.requestContent) { event in
            bridge.onAdobeEvent(event)
        }
        registerListener(type: EventType.edge, source: EventSource.requestContent) { event in
            bridge.onAdobeEvent(event)
        }
        bridge.attach(runtime)
        bridge.onConfiguration(currentConfiguration())
    }

    public func onUnregistered() {
        bridge.detach(runtime)
    }

    public func readyForEvent(_ event: Event) -> Bool {
        true
    }

    private func onSharedStateChange(_ event: Event) {
        switch event.data?[AppsFlyerConstants.STATE_OWNER_KEY] as? String {
        case AppsFlyerConstants.CONFIGURATION_OWNER:
            bridge.onConfiguration(currentConfiguration())
        case AppsFlyerConstants.IDENTITY_OWNER:
            bridge.onIdentityState()
        default:
            break
        }
    }

    private func currentConfiguration() -> LaunchConfig? {
        let state = runtime.getSharedState(extensionName: AppsFlyerConstants.CONFIGURATION_OWNER, event: nil, barrier: false)
        return LaunchConfig.from(state?.value)
    }
}
