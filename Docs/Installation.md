
# 📲 Add the extension to your project

Version 7.x is available only through Swift Package Manager (SPM).

## <a id="SPM">  Swift Package Manager (SPM)
 **Step 1: Open the Add Package Dependency window**  
In Xcode, go to **File** > **Add Packages**.

**Step 2: Add the `AppsFlyerAdobeAEPExtension` GitHub repository**  
Enter the `AppsFlyerAdobeAEPExtension` GitHub repository:  
`https://github.com/AppsFlyerSDK/appsflyer-adobe-mobile-ios-swift-extension.git`

**Step 3: Select the extension version**

**Step 4: Add `AppsFlyerAdobeAEPExtension` to your target**

The package adds the AppsFlyer iOS SDK and the Adobe packages that the extension uses: `AEPCore` and `AEPEdge`.

**Step 5: Add the other Adobe extensions that you register**

The package does not add other Adobe extensions. Add each Adobe extension that your app registers or imports as its own package dependency. For example, add `https://github.com/adobe/aepsdk-core-ios` with the products `AEPIdentity`, `AEPLifecycle`, and `AEPSignal`, and `https://github.com/adobe/aepsdk-analytics-ios` with `AEPAnalytics`.

## <a id="Cocoapods">  CocoaPods (6.x only)

> Version 7.x is not available on CocoaPods. CocoaPods Trunk does not accept new releases. Use Swift Package Manager.

To use version 6.x with CocoaPods:

**Step 1: Install CocoaPods**  
[Download and install](https://guides.cocoapods.org/using/getting-started.html#installation) the latest version of CocoaPods.

**Step 2: Add the dependency**  
Add a 6.x version of `AppsFlyerAdobeAEPExtension` to your project's Podfile:

```
	pod 'AppsFlyerAdobeAEPExtension', '<PLUGIN_VERSION>'
```

**Step 3: Install the dependencies**  
In your terminal, go to your project's root folder and run `pod install`.

**Step 4: Open the Xcode workspace**  
In Xcode, use the `.xcworkspace` file to open the project from this point forward. Do not use the `.xcodeproj` file.
