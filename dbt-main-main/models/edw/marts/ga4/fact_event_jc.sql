 
{{
    config(
    materialized = 'view'
    )
}}

WITH source AS(
    select 
        event_key,
        event_name,
        event_date,
        event_timestamp,
        user_pseudo_id,
        user_id,
        sfcc_id,
        'user_key' AS user_key, --leaving it as hardcoded text for now
        client_key,
        session_key,
        platform,
        session_number,
        is_pdp_view,
        is_page_view,
        is_login,
        is_welcome,
        is_search_result,
        is_view_item,
        is_select_item,
        is_add_to_cart,
        is_remove_from_cart,
        is_view_cart,
        is_add_to_favorite,
        is_remove_from_favorite,
        is_purchase,
        marketing_channel_source,
        stream_id,
        is_app,
        is_engaged_session,
        engagement_time_seconds,
        transaction_id,
        is_transaction,
        is_removed_from_saved_for_later,
        is_add_to_saved_for_later,
        geo_city,
        geo_country,
        geo_continent,
        geo_region,
        geo_sub_continent,
        geo_metro,
        device_category,
        device_mobile_brand_name,
        device_mobile_model_name,
        device_mobile_marketing_name,
        device_mobile_os_hardware_model,
        device_operating_system,
        device_operating_system_version,
        device_vendor_id,
        device_advertising_id,
        device_language,
        device_browser,
        device_browser_version,
        device_web_info_browser,
        device_web_info_browser_version,
        device_web_info_hostname,
        session_default_channel_group,
        session_campaign_name,
        session_campaign_id,
        session_source,
        session_medium,
        manual_ad_content,
        traffic_source_medium,
        traffic_source_source,
        page_type,
        page_division,
        page_location,
        page_referrer,
        search_term,
        updated_at

    from {{ ref('stg_ga4__analytics_jc') }}
)

select * from source