{{
    config(
        materialized="incremental",
        incremental_strategy = "delete+insert",
        unique_key = 'event_date',
        cluster_by = 'event_date',
    )
}}

{{ 
    choose_warehouse('DBT_L_WH','DBT_XL_WH',14400) 
}}

WITH filtered_events AS (
    SELECT
        item_key,
        event_key,
        session_key,
        event_name,
        event_date,
        COALESCE(variant_code, style_id, NULL) as material_id,
        style_id,
        color_id,
        is_app,
        is_add_to_cart,
        is_pdp_view,
        is_add_to_favorite,
        CURRENT_TIMESTAMP as updated_at
    FROM {{ ref('int_ga4__unpack_item_events_jc') }}
    WHERE is_purchase = FALSE
    {{ ga4_ci_lookback('event_date') }}
    {% if is_incremental() %}
        AND event_date >= CURRENT_DATE - INTERVAL '6 DAY'
    {% endif %}
)
SELECT 
    *
FROM filtered_events