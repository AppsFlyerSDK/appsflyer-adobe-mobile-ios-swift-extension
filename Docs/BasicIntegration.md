# 🚀 Set up the SDK and the extension

In 7.x, your app owns the AppsFlyer SDK setup. The extension does not set the dev key, the app ID, the debug mode, or the customer user ID. It does not call `start()`.

Do these steps in your `AppDelegate`, in this order:

1. Register the Adobe extensions, including `AppsFlyerAdobeExtension.self`.
2. In the completion block of `MobileCore.registerExtensions`, set up the AppsFlyer SDK: `initialize(devKey:appId:)`, `isDebug`, your delegates, and `handleLaunchOptions(_:)`.
3. In the same completion block, register a session ready listener.
4. In the session ready block, ask for App Tracking Transparency (ATT) consent, set the customer user ID if you use one, and then call `start()`.

Set up the AppsFlyer SDK only after Adobe registers the extensions. The SDK can request the deferred deep link as soon as it has the dev key and the app ID, before `start()`. The SDK does not send earlier results again. If the SDK gets a result before Adobe registers the extension, Adobe does not get that result.

```swift
import AEPAnalytics
import AEPCore
import AEPIdentity
import AEPLifecycle
import AEPSignal
import AppTrackingTransparency
import AppsFlyerAdobeAEPExtension
import AppsFlyerLib
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    // The SDK keeps only weak references to its delegates. Keep strong references here.
    let conversionListener = ConversionListener()
    let deepLinkListener = DeepLinkListener()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // 1. Register the Adobe extensions.
        MobileCore.configureWith(appId: "REPLACE_WITH_YOUR_ADOBE_KEY")
        MobileCore.registerExtensions([Analytics.self,
                                       Identity.self,
                                       Lifecycle.self,
                                       Signal.self,
                                       AppsFlyerAdobeExtension.self]) {
            DispatchQueue.main.async {
                // 2. Set up the AppsFlyer SDK after Adobe registers the extensions.
                let appsFlyer = AppsFlyerLib.shared()
                appsFlyer.initialize(devKey: "REPLACE_WITH_YOUR_DEV_KEY", appId: "REPLACE_WITH_YOUR_APPLE_APP_ID")
                appsFlyer.isDebug = false // Set to true for testing only.
                appsFlyer.delegate = self.conversionListener
                appsFlyer.deepLinkDelegate = self.deepLinkListener
                appsFlyer.handleLaunchOptions(launchOptions)

                // 3. Register a session ready listener.
                appsFlyer.registerSessionReadyListener {
                    // 4. Ask for ATT consent, then start.
                    if #available(iOS 14, *) {
                        ATTrackingManager.requestTrackingAuthorization { _ in
                            DispatchQueue.main.async { AppsFlyerLib.shared().start() }
                        }
                    } else {
                        AppsFlyerLib.shared().start()
                    }
                }
            }
        }

        if application.applicationState != .background {
            MobileCore.lifecycleStart(additionalContextData: nil)
        }
        return true
    }
}
```

- The SDK calls the session ready block once in each foreground cycle. You can call `start()` each time.
- Adobe Lifecycle: the example starts it at launch in an app without scenes. In such an app, also call `MobileCore.lifecycleStart(additionalContextData: nil)` in `applicationWillEnterForeground(_:)` and `MobileCore.lifecyclePause()` in `applicationDidEnterBackground(_:)`. An app with scenes launches in the background, so the `lifecycleStart` call in the example does not run. In that app, call `lifecycleStart` in `sceneWillEnterForeground(_:)` and `lifecyclePause` in `sceneDidEnterBackground(_:)`.
- `ATTrackingManager` is available on iOS 14 and later. On earlier versions, the example calls `start()` directly.
- `ConversionListener` implements `AppsFlyerLibDelegate`. `DeepLinkListener` implements `AppsFlyerDeepLinkDelegate`. See [Deep linking](/Docs/DeepLink.md).
- To pass links to the SDK, see [Deep linking](/Docs/DeepLink.md#code-setup).
- The extension sends AppsFlyer data to Adobe Analytics and to the Adobe Edge Network. To use the Edge Network, also register `Edge.self` and the Edge Identity extension, and set up a datastream in Adobe.
- For a full example, see the [sample app](/AdobeAEPSample).

## <a id="use-the-ecid-as-the-customer-user-id"> Use the ECID as the customer user ID

In 6.x, the extension set the Adobe Experience Cloud ID (ECID) as the AppsFlyer customer user ID. 7.x does not do this. To keep this behavior, set the customer user ID in the session ready block, before `start()`.

The SDK keeps one session ready block. Use this block in place of the block in step 4, and ask for ATT consent in it as in step 4. `Identity` is the extension from `AEPIdentity`.

```swift
AppsFlyerLib.shared().registerSessionReadyListener {
    Identity.getExperienceCloudId { ecid, _ in
        if let ecid = ecid, !ecid.isEmpty {
            AppsFlyerLib.shared().customerUserID = ecid
        }
        DispatchQueue.main.async { AppsFlyerLib.shared().start() }
    }
}
```

If Adobe does not return an ECID, the example starts the SDK without the customer user ID. The install event then has no customer user ID.

The SDK does not keep the customer user ID between app launches. Set it on each app launch.

## <a id="launch-configuration"> Launch configuration

Set the extension settings in the Adobe Launch dashboard. The settings form has two tabs:

- **SDK 7**: for apps with extension 7.x. This tab opens by default.
- **SDK 6**: for app versions with extension 6.x.

<img src="../gitresources/LaunchAFSettingsSDK7.png" width="550" >

| Setting  | Tab | Used in 7.x | Description   |
| -------- | --- | ----------- | ------------- |
| Bind in-app events for | SDK 7 and SDK 6 | Yes | The Adobe events that go to AppsFlyer as in-app events. See [In-app events](/Docs/InAppEvents.md). |
| Send attribution data to Adobe Analytics | SDK 7 and SDK 6 | Yes | Send the AppsFlyer conversion data to Adobe Analytics and Adobe Edge. Data elements need this setting. See [Track data with Adobe](/Docs/AdobeDataTracking.md). |
| AppsFlyer iOS App ID | SDK 6 | No | Set the app ID in your code with `initialize(devKey:appId:)`. |
| AppsFlyer Dev Key | SDK 6 | No | Set the dev key in your code with `initialize(devKey:appId:)`. |
| Debug Mode | SDK 6 | No | Set `AppsFlyerLib.shared().isDebug` in your code. |
| Delay SDK start until ECID is available | SDK 6 | No | Set the customer user ID in your code. See [Use the ECID as the customer user ID](#use-the-ecid-as-the-customer-user-id). |

The extension ignores the settings that 7.x does not use.

> **Important:** Do not clear the values in the **SDK 6** tab while any version of your app with extension 6.x is in use. All app versions share one Launch configuration. Extension 6.x reads the app ID and the dev key from it, and does not start the AppsFlyer SDK without them. Clear the values only when no app version with 6.x is in use.

If you have version 1.1.0 of the form, you see all settings on one page, and the same rules apply.

> Note: Use **Send attribution data to Adobe Analytics** only if you work only with ad networks that allow you to share user-level data with third-party tools.
