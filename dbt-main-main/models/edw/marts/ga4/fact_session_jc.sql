{{
    config(
        materialized = "incremental",
        incremental_strategy = "merge",
        unique_key = "session_key",
        cluster_by = "session_date",
        on_schema_change = "sync_all_columns"
    )
}}

{{ 
    choose_warehouse('DBT_L_WH','DBT_XL_WH',14400) 
}}

WITH updated_sessions AS(

    --session_key updated in the latest delete+insert block of stg
    SELECT DISTINCT session_key
    FROM {{ ref('stg_ga4__analytics_jc') }} 
    WHERE updated_at >= DATEADD(day, -6, CURRENT_DATE)
    UNION
    SELECT DISTINCT session_key
    FROM {{ ref('fact_item_transaction_jc') }} 
),

base_ga4 AS (
    SELECT
        session_key,
        user_pseudo_id,
        MAX(user_id) AS user_id, --to account for multiple user_id within a user_pseudo_id for the session
        MAX(sfcc_id) AS sfcc_id, --to account for multiple sfcc_id within a user_pseudo_id for the session
        MIN(event_date) AS session_date,
        MAX(is_engaged_session) as is_session_engaged,
        MIN(event_timestamp) as session_start,
        MAX(event_timestamp) as session_end,
        ROUND(DATEDIFF('second', session_start, session_end)) as session_duration_in_seconds,
        COUNT(event_key) as count_events_in_session,
        COUNT_IF(is_page_view) as total_page_views,
        COUNT_IF(is_login) as login,
        COUNT_IF(is_welcome) as welcome,
        COUNT_IF(is_pdp_view) as pdp_views,
        COUNT_IF(is_search_result) as search_results_views,
        COUNT_IF(is_view_item) as view_item,
        COUNT_IF(is_select_item) as  select_item,
        COUNT_IF(is_add_to_cart) as add_to_cart,
        COUNT_IF(is_remove_from_cart) as remove_from_cart,
        COUNT_IF(is_view_cart) as view_cart,
        COUNT_IF(is_add_to_favorite) as add_to_favorite,
        COUNT_IF(is_remove_from_favorite) as remove_from_favorite,
        COUNT(distinct transaction_id) as number_of_transactions,
        COUNT(distinct user_id) as distinct_user_id_in_session,
        distinct_user_id_in_session > 5 is_likely_bot_session,     
        
FROM {{ ref('stg_ga4__analytics_jc')}}
{% if is_incremental() %}

          WHERE session_key IN (SELECT session_key FROM updated_sessions)
          {{ ga4_ci_lookback('event_date') }}

{% else %}
    {{ ga4_ci_lookback('event_date', prefix='WHERE') }}
{% endif %}
    GROUP BY session_key,user_pseudo_id
 ),

transaction_item_source AS (
    SELECT 
        session_key,
        SUM(quantity) as quantity,
        SUM(revenue) as revenue,
        SUM(unit_cost) as unit_cost
    FROM {{ ref('fact_item_transaction_jc') }}
    GROUP BY session_key
),

consolidated AS (
    SELECT
        b.session_key,
        b.user_id,
        b.user_pseudo_id,
        b.sfcc_id,
        b.session_date,
        b.is_session_engaged,
        b.session_start,
        b.session_end,
        b.session_duration_in_seconds,
        session_duration_in_seconds > 86400 AS is_long_running_session,
        b.count_events_in_session,
        b.total_page_views,
        b.login,
        b.welcome,
        b.pdp_views,
        b.search_results_views,
        b.view_item,
        b.select_item,
        b.add_to_cart,
        b.remove_from_cart,
        b.view_cart,
        b.add_to_favorite,
        b.remove_from_favorite,
        b.number_of_transactions,
        b.distinct_user_id_in_session,
        b.is_likely_bot_session,
        COALESCE(t.quantity, 0) as units_sold,
        COALESCE(t.revenue, 0) as revenue,
        COALESCE(t.unit_cost, 0) as unit_cost,
        CURRENT_TIMESTAMP as updated_at
    FROM base_ga4 b
    LEFT JOIN transaction_item_source t
        ON b.session_key = t.session_key
)

SELECT 
   *
FROM consolidated