{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        on_schema_change='append_new_columns'
    )
}}

-- GA4 view-cart events, per product where the event carried items (replaces the "fact GA4 View Cart" statement of
-- USP_POPULATE_GA4). Grain: one row per event_key x material_id (material_id NULL for events without items).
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

item_view_cart as (

    select distinct session_key, event_key, material_id
    from {{ ref('stg_ga4__fact_item_event_jc') }}
    where event_name = 'view_cart'

),

event_view_cart as (

    -- NOTE legacy difference: legacy EXCEPT filtered each table on its own event_date; NOT EXISTS on
    -- (session_key, event_key) classifies events across date boundaries correctly (design D47).
    select distinct e.session_key, e.event_key
    from {{ ref('stg_ga4__fact_event_jc') }} as e
    where e.event_name = 'view_cart'
      and not exists (
          select 1 from item_view_cart as i
          where i.session_key = e.session_key
            and i.event_key = e.event_key
      )

),

events as (

    select distinct
        s.geo_id,
        s.channel_id,
        s.device_id,
        m.product_hash as material_id,
        s.session_date_id,
        i.event_key
    from sessions as s
    inner join item_view_cart as i
        on i.session_key = s.session_key
    left join {{ ref('int_ga4_items__mapped_to_products') }} as m
        on m.material_id = i.material_id

    union all

    select distinct
        s.geo_id,
        s.channel_id,
        s.device_id,
        null::number as material_id,
        s.session_date_id,
        e.event_key
    from sessions as s
    inner join event_view_cart as e
        on e.session_key = s.session_key

)

select
    {{ dbt_utils.generate_surrogate_key(['event_key', 'material_id']) }} as view_cart_key,
    *
from events
