{{ config(materialized='ephemeral') }}

-- Customer loyalty tier as of each transaction's week / fiscal month / quarter / year end, same week last year and
-- prior week (replaces RPT."MADEWELL LOYALTY TIER" (USP_POPULATE_MADEWELL_LOYALTY_TIER)).
-- Grain: one row per mastercustomer_id x date_key x mastercustomer_transaction_sequence.
-- All window values come from the calendar (int_calendar__fiscal_windows / __fiscal_period_ends) instead of the
-- procedure's hardcoded FISCALYEAR = 2026, IN (2023, 2026) and snapshot dates '2026-01-31' / '2025-01-26'.
with windows as (

    select * from {{ ref('int_calendar__fiscal_windows') }}

),

calendar as (

    select * from {{ ref('int_calendar__enriched') }}

),

weekly as (

    select * from {{ ref('fct_customer_weekly_loyalty_tier__mw') }}

),

period_ends as (

    select * from {{ ref('int_calendar__fiscal_period_ends') }}

),

by_month as (

    select w.mastercustomerid, w.fiscalyear, w.fiscalmonth, w.loyalty_tier
    from weekly as w
    inner join period_ends as p
        on p.period_grain = 'month'
       and p.period_end_date = w.date

),

by_quarter as (

    select w.mastercustomerid, w.fiscalyear, w.fiscalquarter, w.loyalty_tier
    from weekly as w
    inner join period_ends as p
        on p.period_grain = 'quarter'
       and p.period_end_date = w.date

),

fixed_year_snapshots as (

    -- NOTE legacy match: legacy takes the FY2024 / FY2025 year tier from two hardcoded loyalty snapshot dates
    -- (var mw_year_tier_snapshot_dates) instead of the fiscal year-end week. 2025-01-26 is a week BEFORE the real
    -- FY2024 year end (2025-02-01); kept to match the deployed procedure until the business confirms the rule.
    -- The procedure orders by tier_sort DESC, which puts an empty tier first.
    select
        w.mastercustomerid,
        w.fiscalyear,
        w.loyalty_tier
    from (
        select *
        from (
            select
                mc.mastercustomerid,
                l.fiscalyear,
                l.fiscalweek,
                l.loyalty_id,
                l.loyalty_tier,
                l.tier_sort
            from (
                select
                    s.external_customer_id as loyalty_id,
                    s.top_tier_name as loyalty_tier,
                    cal.fiscal_year as fiscalyear,
                    cal.fiscal_week as fiscalweek,
                    {{ loyalty_tier_sort('s.top_tier_name', 'mw') }} as tier_sort
                from {{ ref('stg_loyalty_mw__customers_snapshot') }} as s
                inner join calendar as cal
                    on cal.date = s.snapshot_date::date
                where s.snapshot_date::date in ({% for d in var('mw_year_tier_snapshot_dates') %}'{{ d }}'{{ ',' if not loop.last }}{% endfor %})
                  and s.external_customer_id is not null
                qualify row_number() over (partition by s.external_customer_id, cal.fiscal_year, cal.fiscal_week order by tier_sort desc nulls first) = 1
            ) as l
            inner join {{ ref('stg_cdp_mw__customer') }} as c
                on c.c_loyaltyid = l.loyalty_id
            inner join {{ ref('stg_cdp_mw__mastercustomer') }} as mc
                on mc.customerid = c.id
            qualify rank() over (partition by mc.mastercustomerid, l.fiscalyear, l.fiscalweek order by l.tier_sort desc nulls first) = 1
        )
        qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by loyalty_id desc) = 1
    ) as w

),

by_year as (

    -- Year tier = tier at the fiscal year's final week end (current year: last completed week), except the fiscal
    -- years covered by the hardcoded legacy snapshots above.
    select w.mastercustomerid, w.fiscalyear, w.loyalty_tier
    from weekly as w
    inner join period_ends as p
        on p.period_grain = 'year'
       and p.period_end_date = w.date
    where w.fiscalyear not in (select distinct fiscalyear from fixed_year_snapshots)

    union

    select mastercustomerid, fiscalyear, loyalty_tier from fixed_year_snapshots

),

transactions as (

    select distinct
        mastercustomerid,
        transactiontimestampfk,
        mastercustomertransactionsequence
    from {{ ref('stg_cdp_mw__transactionsummary') }}
    where mastercustomerid <> '-1'

),

-- Legacy's current-week branch read TRANSACTIONSUMMARY without the '-1' filter; kept.
transactions_all as (

    select distinct
        mastercustomerid,
        transactiontimestampfk,
        mastercustomertransactionsequence
    from {{ ref('stg_cdp_mw__transactionsummary') }}

),

completed_weeks as (

    select distinct
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier,
        iff(coalesce(csu.loyalty_tier, 'Non-Loyalty') <> 'Non-Loyalty', 'Loyalty', 'Non-Loyalty') as loyalty_flag,
        coalesce(csu_m.loyalty_tier, 'Non-Loyalty') as loyalty_tier_month,
        coalesce(csu_q.loyalty_tier, 'Non-Loyalty') as loyalty_tier_quarter,
        coalesce(csu_y.loyalty_tier, 'Non-Loyalty') as loyalty_tier_year,
        coalesce(csu_ly.loyalty_tier, 'Non-Loyalty') as loyalty_tier_year_ly,
        coalesce(lw.loyalty_tier, 'Non-Loyalty') as lw_loyalty_tier,
        t.id as date_key,
        ts.mastercustomerid as mastercustomer_id,
        ts.mastercustomertransactionsequence as mastercustomer_transaction_sequence
    from transactions as ts
    cross join windows as win
    inner join calendar as t
        on t.id = ts.transactiontimestampfk
    left join weekly as csu
        on csu.mastercustomerid = ts.mastercustomerid
       and csu.fiscalyear = t.fiscal_year
       and csu.fiscalweek = t.fiscal_week
    -- NOTE legacy match: previous week inside the SAME fiscal year, so fiscal week 1 has no previous week and shows
    -- 'Non-Loyalty' (deployed procedure). The corrected alternative (continuous week_seq - 1, crossing the year
    -- boundary) was design D28 and is pending business approval.
    left join weekly as lw
        on lw.mastercustomerid = ts.mastercustomerid
       and lw.fiscalyear = t.fiscal_year
       and lw.fiscalweek = t.fiscal_week - 1
    left join by_month as csu_m
        on csu_m.mastercustomerid = ts.mastercustomerid
       and csu_m.fiscalyear = t.fiscal_year
       and csu_m.fiscalmonth = t.fiscal_month
    left join by_quarter as csu_q
        on csu_q.mastercustomerid = ts.mastercustomerid
       and csu_q.fiscalyear = t.fiscal_year
       and csu_q.fiscalquarter = t.fiscal_quarter
    left join by_year as csu_y
        on csu_y.mastercustomerid = ts.mastercustomerid
       and csu_y.fiscalyear = t.fiscal_year
    -- Legacy BY_YEAR_LY: tier at (last completed fiscal year - 1, last completed fiscal week), joined on the
    -- transaction's fiscal year, so only last-year transactions get a value; others are 'Non-Loyalty'.
    left join weekly as csu_ly
        on csu_ly.mastercustomerid = ts.mastercustomerid
       and csu_ly.fiscalyear = win.last_completed_fiscal_year - 1
       and csu_ly.fiscalweek = win.last_completed_fiscal_week
       and csu_ly.fiscalyear = t.fiscal_year
    where ts.transactiontimestampfk >= win.rolling_start_date_id
      and ts.transactiontimestampfk <= win.last_completed_week_end_id

),

current_week as (

    -- Transactions in the incomplete current week: every period column uses last week's tier.
    select distinct
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier,
        iff(coalesce(csu.loyalty_tier, 'Non-Loyalty') <> 'Non-Loyalty', 'Loyalty', 'Non-Loyalty') as loyalty_flag,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier_month,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier_quarter,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier_year,
        -- Legacy: BY_YEAR_LY never matches current-year transactions.
        'Non-Loyalty' as loyalty_tier_year_ly,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as lw_loyalty_tier,
        t.id as date_key,
        ts.mastercustomerid as mastercustomer_id,
        ts.mastercustomertransactionsequence as mastercustomer_transaction_sequence
    from transactions_all as ts
    -- Legacy match: the procedure joins RPT."DATE" ("Completed Week Flag" = 0), which only runs through yesterday,
    -- so today's partial-day transactions are not included.
    inner join calendar as t
        on t.id = ts.transactiontimestampfk
       and t.completed_week_flag = 0
       and t.date < current_date()
    -- NOTE legacy match: previous week in the same fiscal year (see completed_weeks).
    left join weekly as csu
        on csu.mastercustomerid = ts.mastercustomerid
       and csu.fiscalyear = t.fiscal_year
       and csu.fiscalweek = t.fiscal_week - 1

)

-- Legacy match: SELECT DISTINCT in each part, combined with UNION.
select *, current_timestamp() as last_modified_date
from (
    select * from completed_weeks
    union
    select * from current_week
)
