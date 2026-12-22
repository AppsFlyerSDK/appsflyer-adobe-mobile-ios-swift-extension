## <a id="dma_support"> Send consent for DMA compliance

For the AppsFlyer SDK API that sends consent, see [Send consent for DMA compliance](https://dev.appsflyer.com/hc/docs/ios-send-consent-for-dma-compliance).

The SDK gets consent data in one of two ways:

- **From a Consent Management Platform (CMP)**: If your app uses a CMP that complies with the [Transparency and Consent Framework (TCF) v2.2 protocol](https://iabeurope.eu/tcf-supporting-resources/), the SDK can read the consent data.
- **From the SDK API**: Your app gives the consent data to the SDK directly.

In 7.x, your app always starts the SDK. Give the consent data to the SDK before you call `start()`. Manual mode is not necessary and is removed. See [Manual mode (removed in 7.x)](/Docs/ManualMode.md).

### Use a CMP to collect consent data

A CMP that is compatible with TCF v2.2 collects the DMA consent data and keeps it in `NSUserDefaults`. To let the SDK read this data and send it with each event:

1. Register the Adobe extensions, including `AppsFlyerAdobeExtension.self`.
2. In the completion block of `MobileCore.registerExtensions`, set up the AppsFlyer SDK. Call `AppsFlyerLib.shared().enableTCFDataCollection(true)`.
3. In the same completion block, register a session ready listener.
4. In the session ready block, use the CMP to find out if the user must see the consent dialog in this session.
5. Wait until the CMP confirms that the user made a consent decision and the data is in `NSUserDefaults`.
6. Call `AppsFlyerLib.shared().start()`.

```swift
func application(_ application: UIApplication,
                 didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    MobileCore.configureWith(appId: "REPLACE_WITH_YOUR_ADOBE_KEY")
    MobileCore.registerExtensions([Analytics.self, Identity.self, Lifecycle.self, Signal.self,
                                   AppsFlyerAdobeExtension.self]) {
        DispatchQueue.main.async {
            let appsFlyer = AppsFlyerLib.shared()
            appsFlyer.initialize(devKey: "REPLACE_WITH_YOUR_DEV_KEY", appId: "REPLACE_WITH_YOUR_APPLE_APP_ID")
            appsFlyer.enableTCFDataCollection(true)
            appsFlyer.handleLaunchOptions(launchOptions)

            appsFlyer.registerSessionReadyListener {
                // Show the CMP consent dialog if necessary. Start the SDK when the consent data is ready.
                yourCmp.collectConsentIfNecessary {
                    DispatchQueue.main.async { AppsFlyerLib.shared().start() }
                }
            }
        }
    }

    if application.applicationState != .background {
        MobileCore.lifecycleStart(additionalContextData: nil)
    }
    return true
}
```

`yourCmp.collectConsentIfNecessary` is an example. Use the API of your CMP. For Adobe Lifecycle in an app with scenes, see [Set up the SDK and the extension](/Docs/BasicIntegration.md).

### Collect consent data manually

If your app does not use a CMP that is compatible with TCF v2.2, give the consent data to the SDK with the SDK API.

1. Set up the AppsFlyer SDK and register the Adobe extensions, as in the example above. Do not call `enableTCFDataCollection(true)`.
2. In the session ready block, find out if GDPR applies to the user.
3. If GDPR applies to the user:
   1. Find out if the consent data for this session is available. If it is not, show the consent dialog to get the consent decision of the user.
   2. Make an `AppsFlyerConsent` object with the consent decision of the user.
   3. Call `AppsFlyerLib.shared().setConsentData(_:)` with this object.
4. If GDPR does not apply to the user, call `AppsFlyerLib.shared().setConsentData(_:)` with an `AppsFlyerConsent` object for a user that is not subject to GDPR.
5. Call `AppsFlyerLib.shared().start()`.

```swift
AppsFlyerLib.shared().registerSessionReadyListener {
    // gdprApplies, userAllowsDataUsage, userAllowsAdsPersonalization and userAllowsAdStorage come from your consent flow.
    let consent = AppsFlyerConsent(isUserSubjectToGDPR: NSNumber(value: gdprApplies),
                                   hasConsentForDataUsage: NSNumber(value: userAllowsDataUsage),
                                   hasConsentForAdsPersonalization: NSNumber(value: userAllowsAdsPersonalization),
                                   hasConsentForAdStorage: NSNumber(value: userAllowsAdStorage))
    AppsFlyerLib.shared().setConsentData(consent)
    AppsFlyerLib.shared().start()
}
```
