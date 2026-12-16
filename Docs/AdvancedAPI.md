# 📑 Advanced APIs

- [Uninstall](#uninstall)
- [User invite](#userInvite)
- [In-app purchase validation](#InAppPurchaseValidation)
- [Collect IDFA with ATTrackingManager](#collect)
## <a id="uninstall"> Uninstall
For Uninstall measurement, follow the native SDK documentation [here](https://dev.appsflyer.com/hc/docs/uninstall-measurement-ios).

## <a id="userInvite"> User invite
For User invite, follow the native SDK documentation [here](https://dev.appsflyer.com/hc/docs/user-invite-attribution-ios).

## <a id="InAppPurchaseValidation"> In-app purchase validation
For In-App Purchase Receipt Validation, follow the native SDK documentation [here](https://dev.appsflyer.com/hc/docs/in-app-events-ios#validating-purchases).

## <a id="collect"> Collect IDFA with ATTrackingManager
For enabling App Tracking Transparency (ATT) support, follow the native SDK documentation [here](https://dev.appsflyer.com/hc/docs/integrate-ios-sdk#enabling-app-tracking-transparency-att-support).

In 7.x, do not use `waitForATTUserAuthorization(timeoutInterval:)`. The SDK deprecates it. Ask for ATT consent in the `registerSessionReadyListener` block, before you call `start()`. See [Set up the SDK and the extension](/Docs/BasicIntegration.md).
