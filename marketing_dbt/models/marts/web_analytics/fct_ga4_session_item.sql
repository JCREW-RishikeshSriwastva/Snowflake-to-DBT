{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        on_schema_change='append_new_columns'
    )
}}

-- GA4 session x product engagement (replaces the "fact GA4" statement of USP_POPULATE_GA4 -> rpt."fact GA4").
-- Grain: one row per session_key x product (material_id = dim_marketing_product id; NULL for sessions without items).
-- Incremental delete+insert on session_date_id: every date in the reload window is replaced.
-- NOTE legacy difference: legacy deleted [min, max] event_date of rows updated today but inserted every date >= min
-- (no upper bound), duplicating later dates, and skipped changes made on days the job did not run. Select and
-- delete now use the same bounded window: last var('ga4_reload_days') days through yesterday (design D40).
with sessions as (

    select *
    from {{ ref('int_ga4_sessions__keyed') }}
    where session_date_id <= {{ ga4_reload_end_date_id() }}
    {% if is_incremental() %}
      and session_date_id >= {{ ga4_reload_start_date_id() }}
    {% endif %}

),

item_events as (

    select session_key, material_id, event_name, is_pdp_view, is_add_to_favorite, is_add_to_cart
    from {{ ref('stg_ga4__fact_item_event_jc') }}

)

select
    {{ dbt_utils.generate_surrogate_key(['s.session_key', 'i.product_hash']) }} as session_item_key,
    s.geo_id,
    s.channel_id,
    s.device_id,
    s.session_key,
    iff(s.is_engaged_session = true, 1, 0) as engaged_session_flag,
    -- NOTE legacy difference: one product hash per material (primary category, design D14); legacy counted events
    -- once per product category.
    i.product_hash as material_id,
    s.session_date_id,
    sum(iff(e.is_pdp_view = true, 1, 0)) as pdp_views,
    sum(iff(e.is_add_to_favorite = true, 1, 0)) as add_to_favorite,
    sum(iff(e.is_add_to_cart = true, 1, 0)) as add_to_cart,
    sum(iff(e.event_name = 'view_item', 1, 0)) as view_item,
    -- Placeholder measures kept for BI layouts (design D45, deprecated).
    0 as revenue,
    0 as unit_sold,
    0 as unit_cost,
    0 as view_cart
from sessions as s
left join item_events as e
    on e.session_key = s.session_key
left join {{ ref('int_ga4_items__mapped_to_products') }} as i
    on i.material_id = e.material_id
group by all
