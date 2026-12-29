# In-app events

In-app events show what users do in your app. Define the events that you want to measure, so that you can measure return on investment (ROI) and lifetime value (LTV).

For more information, see the [rich in-app events guide](https://support.appsflyer.com/hc/en-us/articles/115005544169-Rich-in-app-events-guide#introduction).

- [Send Adobe events to AppsFlyer](#LogEvent)
- [Adobe Analytics events](#analytics)
- [Adobe Edge events](#edge)
- [Revenue and currency](#revenue)
- [Events that the extension does not send](#dropped)

##  <a id="LogEvent"> Send Adobe events to AppsFlyer

The extension sends Adobe Analytics events and Adobe Edge events to AppsFlyer as in-app events. In the Adobe Launch configuration of the extension, select the in-app event setting for your app:

<img src="../gitresources/LaunchAFSettingsSDK7.png" width="550" >

| Setting | Adobe Analytics events | Adobe Edge events |
| ------- | ---------------------- | ----------------- |
| Action Events | `MobileCore.track(action:data:)` | All |
| State Events | `MobileCore.track(state:data:)` | All |
| All Events | `MobileCore.track(action:data:)` and `MobileCore.track(state:data:)` | All |
| None | None | None |

If the setting is missing or has an unknown value, the extension sends no events.

The extension needs the Launch configuration to select the events. Before the configuration arrives, the extension keeps up to 100 events. It sends them when the configuration arrives. If there are more than 100 events, the extension drops each new event and logs a warning with the Adobe event name.

If your app stops the AppsFlyer SDK, the extension drops the events. The SDK disconnects the extension when it stops, and it does not connect it again after `start()`. The extension finds the stop only when it gets an Adobe event or a Launch configuration update while the SDK is stopped. Then it connects again on the first Adobe event or configuration update after `start()`:

- If the extension gets no Adobe event and no configuration update while the SDK is stopped, it stays disconnected until the next app launch.
- Conversion data and deep links that the SDK reports before the extension connects again do not go to Adobe.

To make the extension connect again at once, update the Launch configuration after each change of `isStopped`. See [Known limitations](/README.md#known-limitations).

To send in-app events to AppsFlyer directly, use the AppsFlyer SDK. See [Log in-app events](https://dev.appsflyer.com/hc/docs/in-app-events-ios#the-logevent-method).

## <a id="analytics"> Adobe Analytics events

- The in-app event name is the action name or the state name.
- The in-app event values are the context data of the call.
- With **All Events**, a call that has an action and a state gives one in-app event. The event has the action name.

For example, with **All Events** selected, this call:

```swift
MobileCore.track(action: "testAnalyticsAction", data: ["revenue": "200", "currency": "USD", "name": "AppsFlyer"])
```

gives a `testAnalyticsAction` in-app event with a revenue of 200 USD.

## <a id="edge"> Adobe Edge events

- The in-app event name is `xdm.eventName`. If `xdm.eventName` is not set, the name is the Adobe event name.
- The in-app event values are the XDM data without `eventName`, plus the `data` map. If a key is in both maps, the value from `data` is used.

```swift
let event = ExperienceEvent(xdm: ["eventName": "edge_purchase", "revenue": 9.99, "currency": "USD"])
Edge.sendEvent(experienceEvent: event)
```

## <a id="revenue"> Revenue and currency

The extension reads the top-level `revenue` and `currency` keys of the event values.

| Key | In-app event value |
| --- | ------------------ |
| `revenue` | `af_revenue`. A string stays the same. A number becomes a decimal string with no exponent, for example `9.99`. For other types, the extension does not set `af_revenue` and logs a warning. |
| `currency` | `af_currency`. The extension sets it when the event has `currency`. There is no default currency. |

- For Adobe Analytics events, the values also keep `revenue` and `currency`.
- For Adobe Edge events, `af_revenue` and `af_currency` replace `revenue` and `currency`.

## <a id="dropped"> Events that the extension does not send

- Events without a name.
- The events that the extension sends to Adobe: `AppsFlyer Attribution Data` and `AppsFlyer Engagement Data`.
- Adobe Edge events that Adobe Edge Bridge makes from Analytics calls. The extension sends the Analytics call one time only.

**Note:** An in-app event name must not be longer than 45 characters. The dashboard does not show event names that are longer than 45 characters. These events show only in raw data, Pull API, and Push API. For more information, see [In-app events](https://dev.appsflyer.com/hc/docs/in-app-events-sdk).
