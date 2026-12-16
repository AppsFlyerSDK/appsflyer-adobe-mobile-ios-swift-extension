## <a id="manual"> Manual mode (removed in 7.x)

Version 7.x removes `AppsFlyerAdobeExtension.manual`.

In 7.x, the extension never starts the AppsFlyer SDK. Your app always calls `AppsFlyerLib.shared().start()`. You decide when to start the SDK, for example after you collect consent.

To migrate:

1. Remove `AppsFlyerAdobeExtension.manual = true` and `AppsFlyerAdobeExtension.manual = false`.
2. Call `AppsFlyerLib.shared().start()` in the session ready block. See [Set up the SDK and the extension](/Docs/BasicIntegration.md).

For the full list of changes, see [Migrate from 6.x to 7.x](/README.md#migration).
