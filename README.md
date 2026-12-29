<img src="gitresources/AF_Logo_primary_logo.png"  width="400" > 

# AppsFlyer Adobe Mobile iOS Swift Extension (AEP SDK)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](/LICENSE)

🛠 For support, send your issue to support@appsflyer.com.

> *In the issue, include your AppsFlyer account email, your app ID, the steps to reproduce, logs, code snippets, and other relevant information.*

## <a id="plugin-build-for"> This plugin is built for

- iOS AppsFlyer SDK **7.1.0**
- Adobe Experience Platform Mobile SDK **5.x**

## What the extension does

The extension is a bridge between Adobe and AppsFlyer. Your app owns all AppsFlyer SDK setup: the dev key, the app ID, the debug mode, the customer user ID, the delegates, and `start()`.

- AppsFlyer conversion data goes to Adobe. See [Track data with Adobe](/Docs/AdobeDataTracking.md).
- AppsFlyer deep link results go to Adobe. See [Deep linking](/Docs/DeepLink.md).
- Adobe Analytics and Edge events go to AppsFlyer as in-app events. See [In-app events](/Docs/InAppEvents.md).

##  📖 Guides
- [Add the extension to your project](/Docs/Installation.md)
- [Set up the SDK and the extension](/Docs/BasicIntegration.md)
- [In-app events](/Docs/InAppEvents.md)
- [Deep linking](/Docs/DeepLink.md)
- [Advanced APIs](/Docs/AdvancedAPI.md)
- [Testing the integration](/Docs/Testing.md)
- [Public API](/Docs/API.md)
- [Track data with Adobe](/Docs/AdobeDataTracking.md)
- [Send consent for DMA compliance](/Docs/SendConsentForDMACompliance.md)
- [Manual mode (removed in 7.x)](/Docs/ManualMode.md)
- [Sample app](AdobeAEPSample)

## <a id="migration"> Migrate from 6.x to 7.x

7.x is a breaking release. The extension no longer configures or starts the AppsFlyer SDK. Your app does these tasks.

### Migration steps

1. If you use CocoaPods, move to Swift Package Manager. Version 7.x is not available on CocoaPods. See [Installation](/Docs/Installation.md).
2. Add the Adobe extensions that you register, for example `AEPIdentity`, `AEPLifecycle`, and `AEPSignal`, as your own package dependencies. The 7.x package adds only `AEPCore` and `AEPEdge`. In 6.x, the package also added `AEPIdentity`, `AEPLifecycle`, and `AEPSignal`. See [Installation](/Docs/Installation.md).
3. Register the Adobe extensions, including `AppsFlyerAdobeExtension.self`. In the completion block of `MobileCore.registerExtensions`, set up the AppsFlyer SDK: `AppsFlyerLib.shared().initialize(devKey:appId:)`, `isDebug`, your delegates, and `handleLaunchOptions(_:)`. Do not set up the SDK before Adobe registers the extensions: the SDK can request the deferred deep link before `start()`. See [Set up the SDK and the extension](/Docs/BasicIntegration.md).
4. Keep a strong reference to your delegates, for example as properties of your `AppDelegate`. The SDK keeps only a weak reference to them.
5. In the same completion block, call `AppsFlyerLib.shared().registerSessionReadyListener { ... }`, and call `start()` in that block. The SDK does not send earlier results again, so the extension must be registered before the SDK gets them.
6. Replace `waitForATTUserAuthorization(timeoutInterval:)`. SDK 7 deprecates it. Ask for App Tracking Transparency (ATT) consent in the session ready block, before you call `start()`.
7. Set the customer user ID yourself if you need it. In 6.x, the extension set the ECID as the customer user ID. 7.x does not do this. To keep the ECID as the customer user ID, get it with `Identity.getExperienceCloudId` and set `AppsFlyerLib.shared().customerUserID` before `start()`, on each app launch. See [Use the ECID as the customer user ID](/Docs/BasicIntegration.md#use-the-ecid-as-the-customer-user-id).
8. Remove the calls to the removed extension API. Use the replacements in the table below.
9. Pass links to the SDK directly: `AppsFlyerLib.shared().continue(_:restorationHandler:)` and `AppsFlyerLib.shared().handleOpen(_:options:)`. A link that opens the app can arrive before you set up the SDK. Keep it and pass it after the setup, or your deep link delegate does not get the result. See [Deep linking](/Docs/DeepLink.md#code-setup).
10. Remove `onAppOpenAttribution` and `onAppOpenAttributionFailure` from your delegate. The SDK 7 `AppsFlyerLibDelegate` does not have them. Use unified deep linking.
11. Rename `DeepLinkDelegate` to `AppsFlyerDeepLinkDelegate` in your code.
12. Keep the values of **AppsFlyer iOS App ID**, **AppsFlyer Dev Key**, **Debug Mode**, and **Delay SDK start until ECID is available** in the Adobe Launch configuration. They are in the **SDK 6** tab of the settings form. 7.x ignores them, but app versions with extension 6.x read them, and do not start the AppsFlyer SDK without the app ID and the dev key. Clear these values only when no app version with 6.x is in use. See [Launch configuration](/Docs/BasicIntegration.md#launch-configuration).
13. Read the behavior changes below. Update your Adobe reports if they use an affected output.

### Removed API

`AppsFlyerAdobeExtension` keeps only the type that you pass to `MobileCore.registerExtensions`, and `extensionVersion`.

| Removed in 7.x | Replacement |
| --- | --- |
| `AppsFlyerAdobeExtension.manual` | None. Your app always calls `AppsFlyerLib.shared().start()`. |
| `AppsFlyerAdobeExtension.delegate` | `AppsFlyerLib.shared().delegate` |
| `AppsFlyerAdobeExtension.deepLinkDelegate` | `AppsFlyerLib.shared().deepLinkDelegate` |
| `AppsFlyerAttribution.shared.continueUserActivity(userActivity:)` | `AppsFlyerLib.shared().continue(_:restorationHandler:)` |
| `AppsFlyerAttribution.shared.handleOpenUrl(open:options:)` | `AppsFlyerLib.shared().handleOpen(_:options:)` |
| `AppsFlyerAdobeExtension` as `AppsFlyerLibDelegate` and `DeepLinkDelegate` | None. Your app implements the delegates. |
| `Notification.Name.appsflyerBridge`, `Notification.Name.appsflyerDeepLinkDelegateSetter` | None. |
| `URL.queryParameters` | None. |
| Subclasses of `AppsFlyerAdobeExtension` | None. The class is `final`. |

### SDK API changes

| 6.x | 7.x |
| --- | --- |
| `AppsFlyerLib.shared().appsFlyerDevKey = devKey` and `appleAppID = appId` | `AppsFlyerLib.shared().initialize(devKey:appId:)` |
| `waitForATTUserAuthorization(timeoutInterval:)` | `registerSessionReadyListener { ... }`. Ask for ATT consent in the block, then call `start()`. |
| `DeepLinkDelegate` | `AppsFlyerDeepLinkDelegate` |
| `AppsFlyerLibDelegate.onAppOpenAttribution`, `onAppOpenAttributionFailure` | Removed. Use `AppsFlyerDeepLinkDelegate.didResolveDeepLink`. |

### Behavior changes

| Area | 6.x | 7.x |
| --- | --- | --- |
| Installation | CocoaPods or Swift Package Manager. | Swift Package Manager only. |
| SDK setup | The extension set the dev key and the app ID from Launch, and called `start()`. | Your app sets the keys and calls `start()`. |
| Customer user ID | The extension set the ECID as the customer user ID. | The extension does not set it. Your app sets it before `start()`, on each app launch. |
| Your delegates | Your app set them on `AppsFlyerAdobeExtension`. | Your app sets them on `AppsFlyerLib.shared()`. Your delegates and the extension both receive the results. |
| Deep link results to Adobe | Adobe received deep link data only if your app set `AppsFlyerAdobeExtension.deepLinkDelegate`. `notFound` and `failure` sent nothing. | Adobe receives `AppsFlyer Engagement Data` for each result. For `notFound` and `failure`, the data is empty. |
| Deep link results and **Send attribution data to Adobe Analytics** | Adobe received deep link data only when the setting was on. | Adobe receives deep link data for each result. The setting does not apply. |
| Deep link shared state | A deep link changed the extension shared state. | A deep link does not change the shared state. Only the first-launch conversion data sets it. |
| `onAppOpenAttribution` engagement | Adobe received `AppsFlyer Engagement Data`. | Removed. Engagement data comes from deep link results only. |
| **Send attribution data to Adobe Analytics** value | On for any number with the integer part 1, for example `1.5`. | On only for `true` or the number `1`. |
| Unknown `inAppEventSetting` value | Edge events went to AppsFlyer. | No events go to AppsFlyer (`none`). |
| `trackAction` and `trackState` in one Analytics event, with `all` | Two in-app events. | One in-app event, with the action name. |
| Edge event name | `data.eventName` replaced `xdm.eventName`. | `xdm.eventName`. If it is not set, the Adobe event name. |
| The extension's own Edge events | The extension checked only `data.action`. | The extension checks `xdm.action` and `data.action`. It does not send its own events back to AppsFlyer. |
| Adobe Edge Bridge registered | Each `trackAction` and `trackState` went to AppsFlyer twice. | Each call goes to AppsFlyer once, with its name. |
| Numeric `revenue` | No `af_revenue`. | `af_revenue` is a plain decimal string. The device locale does not change it. |
| `af_currency` | Set only with `revenue`. The default was `USD`. | Set when the event has `currency`. There is no default. |
| Events before the Launch configuration | Adobe kept them. | The extension keeps up to 100 events and sends them when the configuration arrives. |
| Stopped SDK | Not handled. | The extension drops events while the SDK is stopped. Your app must tell the extension about each stop and start. See [Known limitations](#known-limitations). |

For the attribution setting, see [Track data with Adobe](/Docs/AdobeDataTracking.md).

## <a id="known-limitations"> Known limitations

### The extension does not connect again after the SDK starts

When your app stops the AppsFlyer SDK (`isStopped = true`), the SDK disconnects the extension. When your app starts the SDK again, the SDK does not connect the extension again. The extension finds the stop only when it gets an Adobe event or a Launch configuration update while the SDK is stopped. Then it connects again on the first event or update after the start. If the extension does not find the stop, it stays disconnected until the next app launch.

This applies when:

- Your app stops the SDK before the first `start()`, for example until the user gives consent.
- Your app stops the SDK and starts it again while the app runs.

Until the extension connects again:

- Adobe does not get the conversion data and the deep link results. On the first launch, Adobe does not get `AppsFlyer Attribution Data`.
- Adobe events do not go to AppsFlyer as in-app events.

**Workaround:** After each change of `isStopped`, update the Launch configuration with an empty dictionary. The update tells the extension about the change, and the extension connects again before the SDK reports results.

```swift
// Stop the SDK.
AppsFlyerLib.shared().isStopped = true
MobileCore.updateConfigurationWith(configDict: [:])

// Start the SDK again.
AppsFlyerLib.shared().isStopped = false
MobileCore.updateConfigurationWith(configDict: [:])
AppsFlyerLib.shared().start()
```

An empty dictionary does not change the configuration. Adobe logs a warning that the overridden configuration is empty. You can ignore this warning.
