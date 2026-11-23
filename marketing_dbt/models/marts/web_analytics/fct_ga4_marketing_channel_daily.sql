{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        on_schema_change='append_new_columns'
    )
}}

-- Daily GA4 sessions and engagement by geography / channel / device (replaces the "Fact Agg - Marketing Channel"
-- statement of USP_POPULATE_GA4). Grain: one row per session_date_id x geo_id x channel_id x device_id.
-- session_count / engaged_session / count_distinct_user are distinct counts: not additive across days or keys.
-- NOTE legacy difference: legacy deleted [min, max] event_date of rows updated today but inserted every date >= min
-- (no upper bound), duplicating later dates, and skipped changes made on days the job did not run. Select and
-- delete now use the same bounded window: last var('ga4_reload_days') days through yesterday (design D40).
-- NOTE legacy difference: this statement used the CDP_JC calendar while the others used the CDP calendar; all GA4
-- facts use int_calendar__enriched (design D41).
with sessions as (

    select *
    from {{ ref('int_ga4_sessions__keyed') }}
    where session_date_id <= {{ ga4_reload_end_date_id() }}
    {% if is_incremental() %}
      and session_date_id >= {{ ga4_reload_start_date_id() }}
    {% endif %}

),

session_facts as (

    -- Sessions without a FACT_SESSION_JC row still count, with zero engagement (design D44).
    select
        s.geo_id,
        s.channel_id,
        s.device_id,
        s.session_date_id,
        s.session_key,
        iff(s.is_engaged_session = true, 1, 0) as engaged_session_flag,
        fs.user_id,
        sum(fs.total_page_views) as total_page_views,
        sum(fs.login) as login,
        sum(fs.welcome) as welcome,
        sum(fs.pdp_views) as pdp_views,
        sum(fs.search_results_views) as search_results_views,
        sum(fs.view_item) as view_item,
        sum(fs.select_item) as select_item,
        sum(fs.add_to_cart) as add_to_cart,
        sum(fs.remove_from_cart) as remove_from_cart,
        sum(fs.view_cart) as view_cart,
        sum(fs.add_to_favorite) as add_to_favorite,
        sum(fs.remove_from_favorite) as remove_from_favorite
    from sessions as s
    left join {{ ref('stg_ga4__fact_session_jc') }} as fs
        on fs.session_key = s.session_key
    group by all

)

select
    {{ dbt_utils.generate_surrogate_key(['session_date_id', 'geo_id', 'channel_id', 'device_id']) }} as marketing_channel_daily_key,
    geo_id,
    channel_id,
    device_id,
    session_date_id,
    count(distinct session_key) as session_count,
    count(distinct iff(engaged_session_flag = 1, session_key, null)) as engaged_session,
    count(distinct user_id) as count_distinct_user,
    sum(total_page_views) as total_page_views,
    sum(login) as login,
    sum(welcome) as welcome,
    sum(pdp_views) as pdp_views,
    sum(search_results_views) as search_results_views,
    sum(view_item) as view_item,
    sum(select_item) as select_item,
    sum(add_to_cart) as add_to_cart,
    sum(remove_from_cart) as remove_from_cart,
    sum(view_cart) as view_cart,
    sum(add_to_favorite) as add_to_favorite,
    sum(remove_from_favorite) as remove_from_favorite,
    -- Placeholder measures kept for BI layouts (design D45, deprecated).
    0 as number_of_transactions,
    0 as revenue,
    0 as unit_cost,
    0 as units_sold
from session_facts
group by geo_id, channel_id, device_id, session_date_id
