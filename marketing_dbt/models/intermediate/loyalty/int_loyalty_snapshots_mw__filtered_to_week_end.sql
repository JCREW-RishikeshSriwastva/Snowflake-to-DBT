{#-
    Persisted weekly loyalty-tier history (replaces rpt.prd_mw_customers_snapshot (USP_POPULATE_MADEWELL_CUSTOMER_TIER)).
    Materialized incremental (not the folder default view) because the loyalty source snapshot table may not
    retain every historical week; full_refresh=false protects the accumulated history. Seed the first run
    from the legacy table (CREATE TABLE ... CLONE) to keep pre-cut-over weeks.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='date',
        full_refresh=false,
        on_schema_change='append_new_columns'
    )
}}

-- Grain: one row per loyalty id (external_customer_id) x tier x fiscal week end.
-- Column set matches the legacy table so it can be seeded by CLONE.
with snapshots as (

    select
        snapshot_date,
        external_customer_id,
        top_tier_name
    from {{ ref('stg_loyalty_mw__customers_snapshot') }}
    where external_customer_id is not null

),

week_ends as (

    select *
    from {{ ref('int_calendar__enriched') }}
    where fiscal_day_of_week = 7
      and fiscal_year >= {{ var('loyalty_snapshot_start_fiscal_year') }}
      and date < current_date()

)

-- The snapshot taken the day after a fiscal week end represents that week's tier.
-- NOTE legacy difference: legacy only inserted when snapshot_date = CURRENT_DATE, so a week was lost
-- whenever the job did not run on that exact day. Here every week-end snapshot newer than the loaded
-- history is loaded; delete+insert on date makes re-runs idempotent (no duplicate weeks).
select distinct
    s.top_tier_name,
    s.external_customer_id,
    w.fiscal_year as fiscalyear,
    w.fiscal_month as fiscalmonth,
    w.fiscal_week as fiscalweek,
    w.fiscal_quarter as fiscalquarter,
    w.date as date,
    {{ loyalty_tier_sort('s.top_tier_name', 'mw') }} as tier_sort
from snapshots as s
inner join week_ends as w
    on s.snapshot_date::date = dateadd(day, 1, w.date)
{% if is_incremental() %}
-- Reprocess the latest loaded week (>=) so rows loaded after the previous run are picked up.

  and s.snapshot_date::date > (select coalesce(max(date), '1900-01-01'::date) from {{ this }})
{% endif %}
