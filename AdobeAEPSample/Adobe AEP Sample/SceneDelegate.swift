//
//  SceneDelegate.swift
//  Adobe AEP Sample
//

import UIKit
import AppsFlyerLib

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // A link that opens the app from the killed state comes in the connection options.
        if let userActivity = connectionOptions.userActivities.first {
            self.scene(scene, continue: userActivity)
        } else {
            self.scene(scene, openURLContexts: connectionOptions.urlContexts)
        }
    }

    // Pass links to the AppsFlyer SDK directly. The extension does not handle links.
    // A link that opens the app waits until AppsFlyer is set up (see PendingLinks).
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        PendingLinks.run {
            AppsFlyerLib.shared().continue(userActivity, restorationHandler: nil)
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        if let url = URLContexts.first?.url {
            PendingLinks.run {
                AppsFlyerLib.shared().handleOpen(url, options: nil)
            }
        }
    }
}
