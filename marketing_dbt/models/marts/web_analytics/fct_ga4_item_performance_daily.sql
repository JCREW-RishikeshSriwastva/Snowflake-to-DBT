{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='event_date_id',
        on_schema_change='append_new_columns'
    )
}}

-- Daily GA4 item performance per product (replaces the "Fact Agg - Item Performance" statement of USP_POPULATE_GA4).
-- Grain: one row per material_id (dim_marketing_product id) x event_date_id.
-- NOTE legacy difference: legacy deleted [min, max] event_date of rows updated today but inserted every date >= min
-- (no upper bound), duplicating later dates, and skipped changes made on days the job did not run. Select and
-- delete now use the same bounded window: last var('ga4_reload_days') days through yesterday (design D40).
with item_performance as (

    -- Legacy match: product key built as in the procedure - ITEM_PERFORMANCE_JC.style_id as the parent-product fallback,
    -- every product category, and the (unused) join to the distinct DIM_ITEM_JC rows, which can repeat a row.
    select
        {{ product_hash_key('ps', 'pcs', 'coalesce(ps.parentproductid, ip.style_id)') }} as material_id,
        c.id as event_date_id,
        0 as units_sold,
        0 as revenue,
        0 as cost,
        sum(ip.cart_additions) as cart_additions,
        sum(ip.pdp_views) as pdp_views,
        sum(ip.wishlist_adds) as wishlist_adds,
        0 as view_item
    from {{ ref('stg_ga4__item_performance_jc') }} as ip
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = ip.event_date
    left join {{ ref('stg_cdp_jc__productsummary') }} as ps
        on ip.material_id = ps.id
    left join (select distinct material_id, division_name, style_id from {{ ref('stg_ga4__dim_item_jc') }}) as ct
        on ps.id = ct.material_id
    left join {{ ref('stg_cdp_jc__productcategoryxref') }} as px
        on px.productid = ps.id
    left join {{ ref('stg_cdp_jc__productcategorysummary') }} as pcs
        on pcs.id = px.productcategoryid
    where c.id <= {{ ga4_reload_end_date_id() }}
    {% if is_incremental() %}
      and c.id >= {{ ga4_reload_start_date_id() }}
    {% endif %}
    group by all

),

view_items as (

    -- NOTE legacy difference: legacy read rpt."fact GA4" from the start date without an upper bound.
    select
        material_id,
        session_date_id as event_date_id,
        0 as units_sold,
        0 as revenue,
        0 as cost,
        0 as cart_additions,
        0 as pdp_views,
        0 as wishlist_adds,
        sum(view_item) as view_item
    from {{ ref('fct_ga4_session_item') }}
    where session_date_id <= {{ ga4_reload_end_date_id() }}
    {% if is_incremental() %}
      and session_date_id >= {{ ga4_reload_start_date_id() }}
    {% endif %}
    group by all

),

-- Legacy match: the procedure combines the two partial results with UNION (implicit DISTINCT) before aggregating.
unioned as (

    select * from item_performance
    union
    select * from view_items

)

select
    {{ dbt_utils.generate_surrogate_key(['material_id', 'event_date_id']) }} as item_performance_daily_key,
    material_id,
    event_date_id,
    sum(units_sold) as units_sold,
    sum(revenue) as revenue,
    sum(cost) as cost,
    sum(cart_additions) as cart_additions,
    sum(pdp_views) as pdp_views,
    sum(wishlist_adds) as wishlist_adds,
    sum(view_item) as view_item
from unioned
group by material_id, event_date_id
