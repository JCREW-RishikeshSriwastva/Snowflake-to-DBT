-- Customer loyalty tier as of each transaction's week / fiscal month / quarter / year end, same week last year and
-- prior week (replaces RPT."PASSPORT LOYALTY TIER" (USP_POPULATE_PASSPORT_LOYALTY_TIER)).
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

    select * from {{ ref('fct_customer_weekly_loyalty_tier__jc') }}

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

by_year as (

    -- Year tier = tier at the fiscal year's final week end (current year: last completed week). The legacy extra
    -- read of two hardcoded year-end snapshots from the loyalty source (tier_2024_fy) is covered by the weekly history.
    -- NOTE legacy difference: legacy read FY2024/FY2025 year tiers from the snapshot taken ON the year-end date;
    -- the weekly history uses the snapshot of the day after, so customers whose tier changed that day can differ.
    select w.mastercustomerid, w.fiscalyear, w.loyalty_tier
    from weekly as w
    inner join period_ends as p
        on p.period_grain = 'year'
       and p.period_end_date = w.date

),

transactions as (

    select distinct
        mastercustomerid,
        transactiontimestampfk,
        mastercustomertransactionsequence
    from {{ ref('stg_cdp_jc__transactionsummary') }}
    where mastercustomerid <> '-1'

),

-- Legacy's current-week branch read TRANSACTIONSUMMARY without the '-1' filter; kept.
transactions_all as (

    select distinct
        mastercustomerid,
        transactiontimestampfk,
        mastercustomertransactionsequence
    from {{ ref('stg_cdp_jc__transactionsummary') }}

),

completed_weeks as (

    select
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
    -- NOTE legacy difference: legacy used fiscalweek - 1 within the same fiscal year, so week 1 never found the
    -- prior (last) week of the previous year. The continuous week sequence crosses the year boundary (design D28).
    left join weekly as lw
        on lw.mastercustomerid = ts.mastercustomerid
       and lw.week_seq = t.fiscal_week_sequence_number - 1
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
    select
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
    inner join calendar as t
        on t.id = ts.transactiontimestampfk
       and t.completed_week_flag = 0
    -- NOTE legacy difference: previous week via the continuous week sequence (year boundary, design D28).
    left join weekly as csu
        on csu.mastercustomerid = ts.mastercustomerid
       and csu.week_seq = t.fiscal_week_sequence_number - 1

)

-- The two parts cover disjoint dates (completed vs incomplete weeks), so UNION ALL is safe.
select *, current_timestamp() as last_modified_date from completed_weeks
union all
select *, current_timestamp() as last_modified_date from current_week
