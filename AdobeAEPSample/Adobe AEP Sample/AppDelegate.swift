//
//  AppDelegate.swift
//  Adobe AEP Sample
//

import AEPAnalytics
import AEPCore
import AEPEdge
import AEPEdgeConsent
import AEPEdgeIdentity
import AEPIdentity
import AEPLifecycle
import AEPSignal
import AppTrackingTransparency
import AppsFlyerAdobeAEPExtension
import AppsFlyerLib
import UIKit

// Replace these values with your own keys.
let adobeAppId = "REPLACE_WITH_YOUR_ADOBE_KEY"
let appsFlyerDevKey = "REPLACE_WITH_YOUR_DEV_KEY"
let appleAppId = "REPLACE_WITH_YOUR_APPLE_APP_ID"

// Where the sample gets the ECID for the customer user ID. classic gives the same ECID that the extension sends to Adobe as appsflyer.ecid.
enum EcidSource { case classic, edge }
let ecidSource = EcidSource.classic

/// Logs only in Debug builds: the messages can hold conversion data and deep link values.
func sampleLog(_ message: String) {
    #if DEBUG
    NSLog("AdobeSample: \(message)")
    #endif
}

// A link can open the app before AppsFlyer is set up. Keep it until the setup is done,
// so that the deep link delegate gets the result. Use on the main thread only.
enum PendingLinks {
    private static var isReady = false
    private static var actions: [() -> Void] = []

    static func run(_ action: @escaping () -> Void) {
        if isReady {
            action()
        } else {
            actions.append(action)
        }
    }

    static func release() {
        isReady = true
        actions.forEach { $0() }
        actions.removeAll()
    }
}

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    // The SDK keeps weak references to its delegates. Keep them here.
    let conversionListener = ConversionListener()
    let deepLinkListener = DeepLinkListener()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        #if DEBUG
        MobileCore.setLogLevel(.debug)
        #endif
        MobileCore.configureWith(appId: adobeAppId)
        // The extension connects to AppsFlyer when Adobe registers it. The SDK does not send earlier
        // results again, and it can request the deferred deep link as soon as it has the keys.
        // So set up and start AppsFlyer only after Adobe has registered the extensions.
        MobileCore.registerExtensions([Analytics.self,
                                       Edge.self,
                                       Consent.self,
                                       AEPIdentity.Identity.self,
                                       AEPEdgeIdentity.Identity.self,
                                       Lifecycle.self,
                                       Signal.self,
                                       AppsFlyerAdobeExtension.self]) {
            sampleLog("AEP Mobile SDK is initialized")
            DispatchQueue.main.async {
                self.setUpAppsFlyer(launchOptions: launchOptions)
                self.startAppsFlyerWhenReady()
            }
        }

        if application.applicationState != .background {
            MobileCore.lifecycleStart(additionalContextData: nil)
        }
        return true
    }

    private func setUpAppsFlyer(launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
        #if DEBUG
        AppsFlyerLib.shared().isDebug = true
        #endif
        AppsFlyerLib.shared().delegate = conversionListener
        AppsFlyerLib.shared().deepLinkDelegate = deepLinkListener
        AppsFlyerLib.shared().initialize(devKey: appsFlyerDevKey, appId: appleAppId)
        AppsFlyerLib.shared().handleLaunchOptions(launchOptions)
        PendingLinks.release()
    }

    private func startAppsFlyerWhenReady() {
        // The SDK calls this block once in each foreground cycle.
        AppsFlyerLib.shared().registerSessionReadyListener { [weak self] in
            self?.requestTrackingAuthorization {
                self?.setEcidAsCustomerUserIdAndStart()
            }
        }
    }

    // The app sets the ECID as the customer user ID on each launch, before start().
    private func setEcidAsCustomerUserIdAndStart() {
        let completion: (String?, Error?) -> Void = { ecid, error in
            if let ecid = ecid, !ecid.isEmpty {
                AppsFlyerLib.shared().customerUserID = ecid
            } else {
                sampleLog("getExperienceCloudId (\(ecidSource)) failed: \(String(describing: error)). Starting without the customer user ID.")
            }
            DispatchQueue.main.async { AppsFlyerLib.shared().start() }
        }
        switch ecidSource {
        case .classic: AEPIdentity.Identity.getExperienceCloudId(completion: completion)
        case .edge: AEPEdgeIdentity.Identity.getExperienceCloudId(completion: completion)
        }
    }

    private func requestTrackingAuthorization(then next: @escaping () -> Void) {
        guard #available(iOS 14, *) else { return next() }
        ATTrackingManager.requestTrackingAuthorization { status in
            sampleLog("ATT status: \(status.rawValue)")
            next()
        }
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    // Links for apps without scenes. This sample uses scenes, see SceneDelegate.
    func application(_ application: UIApplication, continue userActivity: NSUserActivity,
                     restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        PendingLinks.run {
            AppsFlyerLib.shared().continue(userActivity, restorationHandler: nil)
        }
        return true
    }

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        PendingLinks.run {
            AppsFlyerLib.shared().handleOpen(url, options: options)
        }
        return true
    }
}

final class ConversionListener: NSObject, AppsFlyerLibDelegate {
    func onConversionDataSuccess(_ conversionInfo: [AnyHashable: Any]) {
        sampleLog("onConversionDataSuccess: \(conversionInfo)")
    }

    func onConversionDataFail(_ error: Error) {
        sampleLog("onConversionDataFail: \(error.localizedDescription)")
    }
}

final class DeepLinkListener: NSObject, AppsFlyerDeepLinkDelegate {
    func didResolveDeepLink(_ result: DeepLinkResult) {
        sampleLog("onDeepLinking: status \(result.status.rawValue), clickEvent \(result.deepLink?.clickEvent ?? [:]), error \(String(describing: result.error))")
    }
}
