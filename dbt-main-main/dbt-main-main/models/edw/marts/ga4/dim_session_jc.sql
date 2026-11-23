{{ 
    config(
        materialized = 'incremental',
        incremental_strategy = 'merge',
        unique_key = 'session_key',
        on_schema_change = 'sync_all_columns'
    ) 
}}

{{ 
    choose_warehouse(incremental_wh='DBT_L_WH', full_load_wh='DBT_XL_WH', timeout = 14400) 
}}

WITH session_events AS (
    SELECT 
        session_key,
        event_name,
        event_date,
        event_timestamp,
        batch_event_index,
        is_engaged_session,
        is_app,
        geo_city,
        geo_metro,
        geo_region,
        geo_country, 
        geo_continent,
        device_category,
        device_operating_system,
        device_browser,
        device_web_info_hostname,
       -- page_location,
       -- page_type,
       -- page_referrer,
        privacy_info_ads_storage,
        session_source,
        session_medium,
        manual_ad_content,
        session_campaign_id,
        session_campaign_name,
        session_default_channel_group,
        marketing_channel_source
    FROM {{ ref('stg_ga4__analytics_jc') }}
    WHERE session_key IS NOT NULL
    {{ ga4_ci_lookback('event_date') }}
    {% if is_incremental() %}
        AND event_date >= CURRENT_DATE - INTERVAL '6 DAY'
    {% endif %}
),

-- STEP 2: Aggregate at session level
normalized_sessions AS (

    SELECT
        session_key,
        MIN(event_date) AS session_date,
        MIN(event_timestamp) AS session_start,
        MAX(event_timestamp) AS session_end,

        MAX(is_engaged_session) AS is_engaged_session,
        ANY_VALUE(is_app) AS is_app,

        -- Normalized geo/device/consent
        MAX(geo_city) AS geo_city,
        MAX(geo_metro) AS geo_metro,
        MAX(geo_region) AS geo_region,
        MAX(geo_country) AS geo_country,
        MAX(geo_continent) AS geo_continent,

        MAX(device_category) AS device,
        MAX(device_operating_system) AS device_operating_system,
        MAX(device_browser) AS device_browser,
        MAX(device_web_info_hostname) AS device_web_info_hostname,

        -- Campaign/UTM/marketing info
        MAX(session_source) AS session_source,
        MAX(session_medium) AS session_medium,
        MAX(manual_ad_content) AS manual_ad_content,
        MAX(session_campaign_id) AS session_campaign_id,
        MAX(session_campaign_name) AS session_campaign_name,
        MAX(session_default_channel_group) AS session_default_channel_group,
        MAX(marketing_channel_source) AS marketing_channel_source,
		--ANY_VALUE(has_multiple_geo_locations) AS has_multiple_geo_locations,
        (REGEXP_COUNT(
                    LISTAGG(DISTINCT geo_country, '|'), '\\|') > 0
           OR REGEXP_COUNT(LISTAGG(DISTINCT geo_region, '|'), '\\|') > 0
           OR REGEXP_COUNT(LISTAGG(DISTINCT geo_city, '|'), '\\|') > 0
          ) AS has_multiple_geo_locations

    FROM session_events
    GROUP BY session_key

)
    SELECT *,
           CURRENT_TIMESTAMP() AS updated_at
    FROM normalized_sessions
    