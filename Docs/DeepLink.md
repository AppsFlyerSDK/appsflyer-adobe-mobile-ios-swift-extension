# Deep linking

A deep link is a URL that opens a specific location in an app. If the app is installed, the deep link opens that location. If the app is not installed, the link opens the store. After the user installs and opens the app, deferred deep linking opens that location.

- [Deep linking types](#Deep-Linking)
  - [Deferred deep linking (conversion data)](#deferred-deep-linking)
  - [Direct deep linking (removed in SDK 7)](#handle-deeplinking)
  - [Unified deep linking](#unified-deeplinking)
- [Deep link data in Adobe](#adobe)
- [Setup](#setup)
  - [Code setup](#code-setup)
  - [Deep link setup](#deeplink-setup)
    - [Universal Links](#universal-links)
    - [URI scheme](#uri-scheme)

![alt text](https://massets.appsflyer.com/wp-content/uploads/2018/03/21101417/app-installed-Recovered.png "")

#### <a id="Deep-Linking"> Deep linking types

1. Deferred deep linking (conversion data): Show personalized content to new users after they install the app.
2. Unified deep linking: Send new users and existing users to a specific location in the app when they open it.

For more information, see the [Unified deep linking guide](https://dev.appsflyer.com/hc/docs/unified-deep-linking-udl).

###  <a id="deferred-deep-linking"> 1. Deferred deep linking (conversion data)

1. Make a delegate that implements `AppsFlyerLibDelegate`, and set it on `AppsFlyerLib.shared().delegate`. See [Code setup](#code-setup).
2. Implement `onConversionDataSuccess` and `onConversionDataFail`.

```swift
func onConversionDataSuccess(_ data: [AnyHashable: Any]) {
    guard let status = data["af_status"] as? String else { return }
    if status == "Non-organic" {
        print("Non-organic install. Media source: \(data["media_source"] ?? ""), campaign: \(data["campaign"] ?? "")")
    } else {
        print("Organic install")
    }
    if let isFirstLaunch = data["is_first_launch"] as? Bool, isFirstLaunch,
       let deepLinkValue = data["deep_link_value"] {
        // Only OneLink installs have 'deep_link_value'.
        print("Deferred deep link to \(deepLinkValue)")
    }
}

func onConversionDataFail(_ error: Error) {
    print("\(error)")
}
```

###  <a id="handle-deeplinking"> 2. Direct deep linking (removed in SDK 7)

The AppsFlyer iOS SDK 7 removes `onAppOpenAttribution` and `onAppOpenAttributionFailure` from `AppsFlyerLibDelegate`. Use unified deep linking.

###  <a id="unified-deeplinking"> 3. Unified deep linking

The flow:

1. The user clicks a OneLink URL.
2. A Universal Link, a URI scheme, or a deferred deep link sends the link to the SDK.
3. The SDK calls `didResolveDeepLink` and gives the deep link result.
4. Your app uses `deep_link_value` and the other parameters to show the correct content.

> For more information, see [iOS unified deep linking](https://dev.appsflyer.com/hc/docs/ios-unified-deep-linking).

1. Make a delegate that implements `AppsFlyerDeepLinkDelegate`, and set it on `AppsFlyerLib.shared().deepLinkDelegate`. See [Code setup](#code-setup).
2. Implement `didResolveDeepLink`.

```swift
func didResolveDeepLink(_ result: DeepLinkResult) {
    switch result.status {
    case .notFound:
        print("Deep link not found")
        return
    case .failure:
        print("Error: \(String(describing: result.error))")
        return
    case .found:
        print("Deep link found")
    @unknown default:
        return
    }
    guard let deepLink = result.deepLink else { return }
    print(deepLink.isDeferred ? "Deferred deep link" : "Direct deep link")
    print("The deep link value is: \(deepLink.deeplinkValue ?? "Not found")")
}
```

## <a id="adobe"> Deep link data in Adobe

The extension sends each deep link result to Adobe with the name `AppsFlyer Engagement Data`:

- An Adobe Analytics `trackAction` call with the context data in the table below.
- An Adobe Edge event. The XDM data is the same context data.

The **Send attribution data to Adobe Analytics** setting does not apply to deep link results. The extension sends them also when your app does not set a deep link delegate.

| Result | Context data |
| --- | --- |
| `found` | The click event parameters and `is_deferred` (`1` for a deferred deep link, `0` for a direct deep link), each with the prefix `appsflyer.af_engagement_`. |
| `notFound` | Empty. |
| `failure` | Empty. |

A deep link does not change the extension shared state.

Your deep link delegate and the extension both receive the result. For more information, see [Track data with Adobe](/Docs/AdobeDataTracking.md).

---

# <a id="setup"> Setup

###  <a id="code-setup"> Code setup

Set your delegates on `AppsFlyerLib.shared()` when you set up the SDK, in the completion block of `MobileCore.registerExtensions`. See [Set up the SDK and the extension](/Docs/BasicIntegration.md). The SDK keeps only weak references to its delegates. Keep strong references to them, for example as properties of your `AppDelegate`.

```swift
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    let conversionListener = ConversionListener()
    let deepLinkListener = DeepLinkListener()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        MobileCore.registerExtensions([Identity.self, AppsFlyerAdobeExtension.self]) {
            DispatchQueue.main.async {
                // Set up the SDK here: initialize(devKey:appId:) and the delegates. See the basic integration guide.
                AppsFlyerLib.shared().delegate = self.conversionListener
                AppsFlyerLib.shared().deepLinkDelegate = self.deepLinkListener
                // Pass the links that arrived before the setup. See "Links that open the app".
                PendingLinks.release()
            }
        }
        return true
    }

    // Universal Links
    func application(_ application: UIApplication, continue userActivity: NSUserActivity,
                     restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        PendingLinks.run { AppsFlyerLib.shared().continue(userActivity, restorationHandler: nil) }
        return true
    }

    // URI scheme
    func application(_ app: UIApplication, open url: URL,
                     options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        PendingLinks.run { AppsFlyerLib.shared().handleOpen(url, options: options) }
        return true
    }
}

final class ConversionListener: NSObject, AppsFlyerLibDelegate {
    func onConversionDataSuccess(_ conversionInfo: [AnyHashable: Any]) {}
    func onConversionDataFail(_ error: Error) {}
}

final class DeepLinkListener: NSObject, AppsFlyerDeepLinkDelegate {
    func didResolveDeepLink(_ result: DeepLinkResult) {}
}
```

If your app uses `SceneDelegate`, add this code to your `SceneDelegate` class too:

```swift
func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
           options connectionOptions: UIScene.ConnectionOptions) {
    if let userActivity = connectionOptions.userActivities.first {
        self.scene(scene, continue: userActivity)
    } else {
        self.scene(scene, openURLContexts: connectionOptions.urlContexts)
    }
}

func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    PendingLinks.run { AppsFlyerLib.shared().continue(userActivity, restorationHandler: nil) }
}

func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    if let url = URLContexts.first?.url {
        PendingLinks.run { AppsFlyerLib.shared().handleOpen(url, options: nil) }
    }
}
```

In 6.x, the extension had `AppsFlyerAttribution` to keep links until the SDK started. 7.x removes it. Your app keeps the links until the SDK setup is done. `PendingLinks` is in the next section.

#### Links that open the app

You set up the SDK in the completion block of `MobileCore.registerExtensions`. A link that opens the app can arrive before this block runs. If you pass the link to the SDK before you set up the SDK, your deep link delegate does not get the result. Keep the link until the setup is done, then pass it to the SDK.

This example keeps the link calls in a queue. Use it on the main thread only.

```swift
enum PendingLinks {
    private static var isReady = false
    private static var actions: [() -> Void] = []

    static func run(_ action: @escaping () -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        if isReady {
            action()
        } else {
            actions.append(action)
        }
    }

    static func release() {
        dispatchPrecondition(condition: .onQueue(.main))
        isReady = true
        actions.forEach { $0() }
        actions.removeAll()
    }
}

// Wrap each link call in PendingLinks.run, as in the code setup above.

// In the completion block of MobileCore.registerExtensions, after the SDK setup:
PendingLinks.release()
```

The sample app in this repository uses this approach.

###  <a id="deeplink-setup">  Deeplink Setup
<a id="universal-links"> **Universal links**</br>
For more on Universal Links check out the guide [here](https://support.appsflyer.com/hc/en-us/articles/208874366-OneLink-Deep-Linking-Guide#setups-universal-links).
    
Essentially, the Universal Links method links between an iOS mobile app and an associate website/domain, such as AppsFlyer’s OneLink domain (xxx.onelink.me). To do so, it is required to:

1. Configure OneLink sub-domain and link to mobile app (by hosting the ‘apple-app-site-association’ file - AppsFlyer takes care of this part in the onelink setup on your dashboard)
2. Configure the mobile app to register approved domains: see [here](https://dev.appsflyer.com/hc/docs/initial-setup-2#configuring-mobile-apps-to-register-approved-domains)
</br>
</br>

<a id="uri-scheme"> **URI scheme**</br>
A URI scheme is a URL that leads users directly to the mobile app.</br>
When an app user enters a URI scheme in a browser address bar box, or clicks on a link based on a URI scheme, the app launches and the user is deep-linked.</br>
Whenever a Universal Link fails to open the app, the URI scheme can be used as a fallback to open the application.</br>
1. Deciding on a URI scheme: see [here](https://dev.appsflyer.com/hc/docs/initial-setup-2#deciding-on-a-uri-scheme)
2. Adding URI scheme: see [here](https://dev.appsflyer.com/hc/docs/initial-setup-2#adding-uri-scheme)