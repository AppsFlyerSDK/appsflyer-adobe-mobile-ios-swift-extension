# 📑 APIs

## AppsFlyerAdobeExtension

`AppsFlyerAdobeExtension` is an Adobe Experience Platform extension. Your app uses it only to register the extension with Adobe:

```swift
MobileCore.registerExtensions([Identity.self, AppsFlyerAdobeExtension.self]) {
    // Set up the AppsFlyer SDK here. See the basic integration guide.
}
```

| Name | Type | Description |
| --- | --- | --- |
| `AppsFlyerAdobeExtension.extensionVersion` | `String` | The version of the extension. |

The extension has no other public API.

## Removed in 7.x

`AppsFlyerAdobeExtension.delegate`, `AppsFlyerAdobeExtension.deepLinkDelegate`, `AppsFlyerAdobeExtension.manual`, and `AppsFlyerAttribution` are removed. See [Migrate from 6.x to 7.x](/README.md#migration).

## Native SDK API

Use the `AppsFlyerLib.shared()` object for all AppsFlyer SDK setup and calls:

```swift
AppsFlyerLib.shared().delegate = conversionListener
AppsFlyerLib.shared().deepLinkDelegate = deepLinkListener
```

The SDK keeps only weak references to its delegates. Keep strong references to them in your app.

For the full iOS SDK reference, see [iOS SDK reference](https://dev.appsflyer.com/hc/docs/ios-sdk-reference).
