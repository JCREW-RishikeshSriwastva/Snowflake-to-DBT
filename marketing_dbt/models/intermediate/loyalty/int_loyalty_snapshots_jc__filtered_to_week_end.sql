{#-
    Persisted weekly loyalty-tier history (replaces rpt.prd_jc_customers_snapshot (USP_POPULATE_PASSPORT_CUSTOMER_TIER)).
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

-- Grain: one row per source snapshot row (loyalty id x tier, duplicates kept) x fiscal week end.
-- Column set matches the legacy table so it can be seeded by CLONE.
with snapshots as (

    select
        snapshot_date,
        external_customer_id,
        top_tier_name
    from {{ ref('stg_loyalty_jc__customers_snapshot') }}
    where external_customer_id is not null

),

week_ends as (

    select * from {{ ref('int_loyalty_snapshot_week_ends') }}

)

-- The snapshot taken the day after a fiscal week end represents that week's tier.
-- NOTE legacy difference: legacy only inserted when snapshot_date = CURRENT_DATE, so a week was lost
-- whenever the job did not run on that exact day. Here every week-end snapshot newer than the loaded
-- history is loaded; delete+insert on date makes re-runs idempotent (no duplicate weeks).
-- Legacy match: duplicate source rows are kept (no DISTINCT), as in the procedure; the coupon amounts depend on them.
select
    s.top_tier_name,
    s.external_customer_id,
    w.fiscal_year as fiscalyear,
    w.fiscal_month as fiscalmonth,
    w.fiscal_week as fiscalweek,
    w.fiscal_quarter as fiscalquarter,
    w.date as date,
    {{ loyalty_tier_sort('s.top_tier_name', 'jc') }} as tier_sort
from snapshots as s
inner join week_ends as w
    on s.snapshot_date::date = dateadd(day, 1, w.date)
{% if is_incremental() %}
-- Reprocess the latest loaded week (>=) so rows loaded after the previous run are picked up.

  and s.snapshot_date::date > (select coalesce(max(date), '1900-01-01'::date) from {{ this }})
{% endif %}
