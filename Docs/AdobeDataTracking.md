# Track data with Adobe

This page shows how the extension sends AppsFlyer data to Adobe: conversion data and deep link data.

## Table of contents

- [Data elements](#data-elements)
- [Attribution data in Adobe](#attr-data)
- [Deep link data in Adobe](#deeplink-data)
- [ECID](#wait-for-ecid)

##  <a id="data-elements"> Data elements

The extension supports these data elements:

> The extension sets the data elements in its shared state. It does this only on the first launch, when it receives the conversion data.

| Name            | Key               |
| --------------  | -----------       |
|  AppsFlyer ID   |   appsflyer_id    |
|  Attribution Status   |   af_status    |
|  Campaign   |   campaign    |
|  Media Source   |   media_source    |
|  AppsFlyer SDK Version   |   sdk_version    |
|  Agency   |   agency    |
|  Campaign ID   |   campaign_id    |
|  Click Time   |   click_time    |
|  Install Time   |   install_time    |
|  Ad ID   |   ad_id    |
|  Retargeting Conversion Type   |   retargeting_conversion_type    |
|  Af Keywords    |   af_keywords    |

The shared state contains:

- The conversion data, without `is_first_launch`.
- `appsflyer_id`.
- `sdk_version`.
- `media_source` with the value `organic`, if the conversion data does not have `media_source`.

For more information about the keys, see [Conversion data payloads and scenarios](https://support.appsflyer.com/hc/en-us/articles/360000726098-Conversion-data-payloads-and-scenarios).

> The data elements work only when the **Send attribution data to Adobe Analytics** setting is on in the Launch configuration.

##  <a id="attr-data"> Attribution data in Adobe

When the **Send attribution data to Adobe Analytics** setting is on, the extension sends the conversion data to Adobe with the name `AppsFlyer Attribution Data`:

- An Adobe Analytics `trackAction` call.
- An Adobe Edge event. The XDM data is the same context data as in the Analytics call.

The rules:

1. The extension sends the data only on the first launch (`is_first_launch` is `true`).
2. The context data is a copy of the conversion data, plus `appsflyer_id` and `ecid`.
3. Each key has the prefix `appsflyer.`.
4. Each value is a string. Booleans are `"1"` or `"0"`. A null value (`NSNull`) is the string `"<null>"`.
5. If the SDK reports a conversion data failure, the extension logs it. It sends nothing to Adobe.
6. If the conversion data arrives before the Launch configuration, the extension keeps it. It sends the data when the configuration arrives and the setting is on.

Organic example of the Analytics event:

```yaml
{
        class: Event,
        name: Analytics Track,
        type: com.adobe.eventtype.generic.track,
        source: com.adobe.eventsource.requestcontent,
        data: {
            "action" : "AppsFlyer Attribution Data",
            "contextdata" : {
                "appsflyer.appsflyer_id" : "1589810776752-6880051***1087",
                "appsflyer.ecid" : "4517********************5729",
                "appsflyer.af_status" : "Organic",
                "appsflyer.af_message" : "organic install",
                "appsflyer.install_time" : "2020-05-18 14:06:19.154",
                "appsflyer.is_first_launch" : "1"
            }
        }
    }
```

Non-organic example of the Analytics event:

```yaml
{
        class: Event,
        name: Analytics Track,
        eventNumber: 13,
        uniqueIdentifier: ef1c9625-8eb0-****-****-202c10203ca8,
        source: com.adobe.eventsource.requestcontent,
        type: com.adobe.eventtype.generic.track,
        pairId: null,
        responsePairId: a49fab46-2dd0-****-****-b4a9ba82dd3d,
        timestamp: 1589814096088,
        data: {
            "action" : "AppsFlyer Attribution Data",
            "contextdata" : {
                "appsflyer.adgroup" : "<null>",
                "appsflyer.af_click_lookback" : "7d",
                "appsflyer.esp_name" : "<null>",
                "appsflyer.is_universal_link" : "<null>",
                "appsflyer.appsflyer_id" : "1589814094317-3288*****557929",
                "appsflyer.ecid" : "4517********************5729",
                "appsflyer.is_first_launch" : "1",
                "appsflyer.af_cpi" : "<null>",
                "appsflyer.campaign_id" : "<null>",
                "appsflyer.orig_cost" : "0.0",
                "appsflyer.iscache" : "1",
                "appsflyer.adgroup_id" : "<null>",
                "appsflyer.match_type" : "id_matching",
                "appsflyer.advertising_id" : "7ce7ba7d-2b6b-****-****-2158bdf3e2f6",
                "appsflyer.agency" : "<null>",
                "appsflyer.af_status" : "Non-organic",
                "appsflyer.campaign" : "None",
                "appsflyer.install_time" : "2020-05-18 15:01:36.502",
                "appsflyer.media_source" : "af_test",
                "appsflyer.af_siteid" : "<null>",
                "appsflyer.cost_cents_USD" : "0",
                "appsflyer.adset_id" : "<null>",
                "appsflyer.redirect_response_data" : "<null>",
                "appsflyer.is_branded_link" : "<null>",
                "appsflyer.retargeting_conversion_type" : "none",
                "appsflyer.http_referrer" : "https://test.com/test/",
                "appsflyer.engmnt_source" : "<null>",
                "appsflyer.af_sub1" : "<null>",
                "appsflyer.click_time" : "2020-05-18 15:01:29.170",
                "appsflyer.af_sub3" : "<null>",
                "appsflyer.af_sub2" : "<null>",
                "appsflyer.adset" : "<null>",
                "appsflyer.af_sub5" : "<null>",
                "appsflyer.af_sub4" : "<null>"
            }
        }
    }
```
    
##  <a id="deeplink-data"> Deep link data in Adobe

The extension sends each deep link result to Adobe with the name `AppsFlyer Engagement Data`:

- An Adobe Analytics `trackAction` call.
- An Adobe Edge event. The XDM data is the same context data as in the Analytics call.

The rules:

1. For a `found` result, the context data is a copy of the click event parameters.
2. For a `found` result, the extension also adds `is_deferred`. The value is `"1"` for a deferred deep link and `"0"` for a direct deep link.
3. Each key has the prefix `appsflyer.af_engagement_`.
4. For `notFound` and `failure` results, the context data is empty. The extension logs the status.
5. The **Send attribution data to Adobe Analytics** setting does not apply to deep link results.
6. The extension does not add `appsflyer_id` to deep link data.
7. A deep link does not change the extension shared state.
8. Your deep link delegate and the extension both receive the result.

Example of the Analytics event for a `found` result:

```yaml
{
        class: Event,
        name: Analytics Track,
        eventNumber: 17,
        uniqueIdentifier: 5b51d80b-9bc7-****-****-d579a77ca356,
        source: com.adobe.eventsource.requestcontent,
        type: com.adobe.eventtype.generic.track,
        pairId: null,
        responsePairId: b7c39fd0-0f02-****-****-f8718b12dc88,
        timestamp: 1589811327647,
        data: {
            "action" : "AppsFlyer Engagement Data",
            "contextdata" : {
                "appsflyer.af_engagement_link" : "https://yourapp.onelink.me/AbCd/summer",
                "appsflyer.af_engagement_deep_link_value" : "product_123",
                "appsflyer.af_engagement_campaign" : "summer_sale",
                "appsflyer.af_engagement_media_source" : "email",
                "appsflyer.af_engagement_is_deferred" : "0"
            }
        }
    }
```

##  <a id="wait-for-ecid"> ECID

The extension adds the Adobe Experience Cloud ID (ECID) to the attribution data as `appsflyer.ecid`.

- The extension reads the ECID from the Adobe Identity extension (`AEPIdentity`). It does not read the ECID from Adobe Edge Identity. If your app registers only Edge Identity, the attribution data has no ECID.
- If Identity is registered but does not have the ECID yet, the extension waits up to 5 seconds. If the ECID does not arrive in this time, the extension sends the attribution data without the ECID.
- If Identity is not registered, the extension sends the attribution data without the ECID.

In 7.x, the extension does not set the ECID as the AppsFlyer customer user ID. The **Delay SDK start until ECID is available** setting is not used. To set the ECID as the customer user ID, see [Use the ECID as the customer user ID](/Docs/BasicIntegration.md#use-the-ecid-as-the-customer-user-id).
