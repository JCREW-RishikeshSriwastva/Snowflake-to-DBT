{% docs stg_ga4_event_key %}
Unique identifier for each event, generated from event metadata and flattened parameters
{% enddocs %}

{% docs stg_ga4_client_key %}
Unique identifier for each client, generated from stream_id (app vs web) and user_pseudo_id
{% enddocs %}

{% docs stg_ga4_session_key %}
Unique identifier for each session, generated from client_key and GA session_id
{% enddocs %}

{% docs stg_ga4_event_name %}
Name of the GA4 event (e.g., page_view, purchase, add_to_cart)
{% enddocs %}

{% docs stg_ga4_event_date %}
Date when the event occurred (YYYY-MM-DD date)
{% enddocs %}

{% docs stg_ga4_event_timestamp %}
Timestamp when the event occurred, stored as a datetime with millisecond precision
{% enddocs %}

{% docs stg_ga4_batch_event_index %}
Index of the event within the batch processing sequence
{% enddocs %}

{% docs stg_ga4_user_pseudo_id %}
Pseudonymous identifier for the user (GA4 client_id)
{% enddocs %}

{% docs stg_ga4_user_id %}
User ID that relates to SFCC (Salesforce Commerce Cloud) User ID in our internal system
{% enddocs %}

{% docs stg_ga4_platform %}
Platform where the event occurred (WEB, IOS, ANDROID)
{% enddocs %}

{% docs stg_ga4_stream_id %}
GA4 data property identifier to identify web vs app
{% enddocs %}

{% docs stg_ga4_session_number %}
Sequential session number for the user (unreliable if cookies are cleared)
{% enddocs %}

{% docs stg_ga4_geo_city %}
City where the event originated
{% enddocs %}

{% docs stg_ga4_geo_metro %}
Metro area where the event originated
{% enddocs %}

{% docs stg_ga4_geo_region %}
Region/state where the event originated
{% enddocs %}

{% docs stg_ga4_geo_country %}
Country where the event originated
{% enddocs %}

{% docs stg_ga4_geo_continent %}
Continent where the event originated
{% enddocs %}

{% docs stg_ga4_geo_sub_continent %}
Sub-continent where the event originated
{% enddocs %}

{% docs stg_ga4_device_category %}
Category of device (desktop, mobile, tablet)
{% enddocs %}

{% docs stg_ga4_device_operating_system %}
Operating system of the user's device
{% enddocs %}

{% docs stg_ga4_device_browser %}
Browser used by the user
{% enddocs %}

{% docs stg_ga4_device_web_info_hostname %}
Hostname of the website
{% enddocs %}

{% docs stg_ga4_device_language %}
Language setting of the user's device
{% enddocs %}

{% docs stg_ga4_device_vendor_id %}
Vendor identifier for the device
{% enddocs %}

{% docs stg_ga4_device_advertising_id %}
Advertising identifier for the device
{% enddocs %}

{% docs stg_ga4_device_browser_version %}
Version of the browser
{% enddocs %}

{% docs stg_ga4_device_mobile_brand_name %}
Brand name of the mobile device
{% enddocs %}

{% docs stg_ga4_device_mobile_marketing_name %}
Marketing name of the mobile device
{% enddocs %}

{% docs stg_ga4_device_mobile_model_name %}
Model name of the mobile device
{% enddocs %}

{% docs stg_ga4_device_mobile_os_hardware_model %}
Hardware model of the mobile device OS
{% enddocs %}

{% docs stg_ga4_device_operating_system_version %}
Version of the operating system
{% enddocs %}

{% docs stg_ga4_device_web_info_browser %}
Browser information from web events
{% enddocs %}

{% docs stg_ga4_device_web_info_browser_version %}
Browser version from web events
{% enddocs %}

{% docs stg_ga4_session_default_channel_group %}
Default channel grouping for the session (Organic Search, Direct, etc.)
{% enddocs %}

{% docs stg_ga4_marketing_channel_source %}
Primary marketing channel source for attribution
{% enddocs %}

{% docs stg_ga4_session_campaign_name %}
Marketing campaign name for the session
{% enddocs %}

{% docs stg_ga4_session_campaign_id %}
Marketing campaign ID for the session
{% enddocs %}

{% docs stg_ga4_session_source %}
Traffic source for the session (google, facebook, etc.)
{% enddocs %}

{% docs stg_ga4_session_medium %}
Traffic medium for the session (organic, cpc, email, etc.)
{% enddocs %}

{% docs stg_ga4_manual_ad_content %}
Manual campaign content parameter
{% enddocs %}

{% docs stg_ga4_traffic_source_medium %}
Medium of the traffic source for this specific event
{% enddocs %}

{% docs stg_ga4_traffic_source_source %}
Source of the traffic for this specific event
{% enddocs %}

{% docs stg_ga4_is_engaged_session %}
Boolean flag indicating if this event is part of an engaged session.

A session is *engaged* if it satisfies **any** of these conditions:
1. **Lasts 10 seconds or longer**,

2. **Has one or more conversion events**, or

3. **Has two or more pageviews or screenviews**.
{% enddocs %}

{% docs stg_ga4_page_title %}
Title of the page where the event occurred
{% enddocs %}

{% docs stg_ga4_page_type %}
Type of page (pdp, plp, homepage, etc.)
{% enddocs %}

{% docs stg_ga4_page_division %}
Business division associated with the page (mens, womens, kids)
{% enddocs %}

{% docs stg_ga4_page_location %}
Full URL of the page where the event occurred
{% enddocs %}

{% docs stg_ga4_page_referrer %}
URL of the referring page
{% enddocs %}

{% docs stg_ga4_search_term %}
Search term used (for search events)
{% enddocs %}

{% docs stg_ga4_transaction_id %}
Unique identifier for e-commerce transactions
{% enddocs %}

{% docs stg_ga4_is_removed_from_saved_for_later %}
Boolean flag for remove_from_saved_for_later events
{% enddocs %}

{% docs stg_ga4_is_remove_from_cart %}
Boolean flag for remove_from_cart events
{% enddocs %}

{% docs stg_ga4_is_add_to_saved_for_later %}
Boolean flag for add_to_saved_for_later events
{% enddocs %}

{% docs stg_ga4_is_add_to_favorite %}
Boolean flag for add_to_favorite events
{% enddocs %}

{% docs stg_ga4_is_remove_from_favorite %}
Boolean flag for remove_from_favorite events
{% enddocs %}

{% docs stg_ga4_is_add_to_cart %}
Boolean flag for add_to_cart events
{% enddocs %}

{% docs stg_ga4_is_login %}
Boolean flag for login events
{% enddocs %}

{% docs stg_ga4_is_page_view %}
Boolean flag for page_view events
{% enddocs %}

{% docs stg_ga4_is_pdp_view %}
Boolean flag for product detail page view events
{% enddocs %}

{% docs stg_ga4_is_welcome %}
Boolean flag for welcome events
{% enddocs %}

{% docs stg_ga4_is_search_result %}
Boolean flag for search_result events
{% enddocs %}

{% docs stg_ga4_is_select_item %}
Boolean flag for select_item events
{% enddocs %}

{% docs stg_ga4_is_view_cart %}
Boolean flag for view_cart events
{% enddocs %}

{% docs stg_ga4_is_view_item %}
Boolean flag for view_item events
{% enddocs %}

{% docs stg_ga4_is_purchase %}
Boolean flag indicating if the event is of purchase type
{% enddocs %}

{% docs stg_ga4_is_transaction %}
Boolean flag indicating if the event is associated with a transaction
{% enddocs %}

{% docs stg_ga4_is_app %}
Boolean flag indicating if the event came from a mobile app (iOS or Android)
{% enddocs %}

{% docs pdp_view_definition %}
A PDP View is defined as when the user initiates a page view event AND the page type contains the characters pdp.
Not all page views are PDP views.
{% enddocs %}