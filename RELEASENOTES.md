### 7.1.0
* Breaking release: the extension is now a bridge between Adobe and the AppsFlyer iOS SDK 7.1.0. Your app sets up and starts the AppsFlyer SDK
* Set the dev key and the app ID in your code with `initialize(devKey:appId:)`, and call `start()` yourself. The extension ignores the Launch settings for the dev key, the app ID, debug mode, and Wait for ECID
* Set your conversion and deep link delegates on `AppsFlyerLib.shared()`. Your delegates and the extension both receive the results
* The extension no longer sets the ECID as the customer user ID. Set `customerUserID` before `start()` if you need it
* The Launch setting "Send attribution data" (`appsFlyerTrackAttrData`) still controls if conversion data goes to Adobe. It is on only for `true` or the number `1`. Deep link results go to Adobe with any value
* Removed `AppsFlyerAdobeExtension.manual`, `delegate`, and `deepLinkDelegate`, and `AppsFlyerAttribution`
* Swift Package Manager only. Version 7.x is not available on CocoaPods
* The package adds only `AEPCore` and `AEPEdge`. Add the other Adobe extensions that you register to your app
* Known limitation: after each change of `isStopped`, your app must update the Launch configuration with `MobileCore.updateConfigurationWith(configDict: [:])`. If it does not, the extension can stay disconnected until the next app launch
* Migration guide and known limitations: https://github.com/AppsFlyerSDK/appsflyer-adobe-mobile-ios-swift-extension#readme

### 6.17.81
* * Fix SPM dependency conflict by widening Adobe AEP SDK range to 5.x (`aepsdk-core-ios` and `aepsdk-edge-ios` now `.upToNextMajor(from: "5.0.0")`)

### 6.17.8
* * Appsflyer SDK dependency to 6.17.8

### 6.17.7
* * Appsflyer SDK dependency to 6.17.7

### 6.17.2
* * Appsflyer SDK dependency to 6.17.2

### 6.16.2
* * Appsflyer SDK dependency to 6.16.2

### 6.15.1


### 6.15.0
