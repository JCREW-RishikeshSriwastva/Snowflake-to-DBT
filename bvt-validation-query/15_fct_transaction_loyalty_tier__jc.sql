/*
================================================================================
 BVT - J.Crew / Factory | File 15: fct_transaction_loyalty_tier__jc (6 checks)
--------------------------------------------------------------------------------
 Grain: one row per master customer x date_key x master customer transaction
 sequence, with the customer's tier for the week, month, quarter, year, last
 year and last week.
 Tiers come from FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__JC (an upstream fact), so
 the checks use it as an input; the weekly file covers the tier derivation.
 Window: rolling_start_date_id (start of FY-2) up to the last completed week,
 plus the current-week branch through yesterday.
 JC tiers: Green / Navy / Gold (macro loyalty_tier_sort, program 'jc'), plus
 'Non-Loyalty' when a transaction has no weekly tier. The year tier uses the
 legacy hardcoded snapshot dates (var jc_year_tier_snapshot_dates =
 2025-01-26, 2026-01-31) for those fiscal years; it is covered by TIER DOMAIN
 only, not reconciled.
 Integrity checks: staging returns 0, processed returns violations x 10.
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] TRANSACTIONS BY MONTH AND TIER                        (RECONCILIATION)
-- Compares : distinct CDP transactions joined to the weekly tier fact vs the
--            rows in FCT_TRANSACTION_LOYALTY_TIER__JC, for the last 3 fiscal
--            months inside the rolling window
-- Key      : fiscal year-month | tier, e.g. '2026-11|Green'
-- TTL_CUST : transactions (master customer x timestamp x sequence)
-- DMD      : distinct master customers
-- Filters  : completed weeks only, master customer '-1' excluded, a
--            transaction with no weekly tier counts as 'Non-Loyalty'
-- Fails if : any key differs by more than 5
-- Why      : proves every transaction gets the right tier and none is lost
-- --------------------------------------------------------------------------
('fct_transaction_loyalty_tier__jc', 'JC', 'TRANSACTIONS BY MONTH AND TIER', 'RECONCILIATION',
 'For the last 3 fiscal months in the rolling window (completed weeks): distinct CDP transactions (master x timestamp x sequence, excluding master -1) joined to the weekly tier fact, Non-Loyalty when no match, vs fact rows. TTL_CUST = transactions, DMD = distinct masters.',
$$with months as (
    select distinct c.fiscal_year, c.fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.id between w.rolling_start_date_id and w.last_completed_week_end_id
    qualify dense_rank() over (order by c.fiscal_year desc, c.fiscal_month desc) <= 3
),
cal as (
    select c.id, c.fiscal_year, c.fiscal_month, c.fiscal_week
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    inner join months as m on m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.id between w.rolling_start_date_id and w.last_completed_week_end_id
),
ts as (
    select distinct mastercustomerid, transactiontimestampfk, mastercustomertransactionsequence
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY
    where mastercustomerid <> '-1'
)
select (cal.fiscal_year || '-' || lpad(cal.fiscal_month, 2, '0') || '|' || coalesce(wk.loyalty_tier, 'Non-Loyalty'))::varchar as key,
    count(*) as ttl_cust, count(distinct ts.mastercustomerid) as dmd
from ts
inner join cal on cal.id = ts.transactiontimestampfk
left join EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__JC as wk
    on wk.mastercustomerid = ts.mastercustomerid and wk.fiscalyear = cal.fiscal_year and wk.fiscalweek = cal.fiscal_week
group by 1$$,
$$with months as (
    select distinct c.fiscal_year, c.fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.id between w.rolling_start_date_id and w.last_completed_week_end_id
    qualify dense_rank() over (order by c.fiscal_year desc, c.fiscal_month desc) <= 3
),
cal as (
    select c.id, c.fiscal_year, c.fiscal_month, c.fiscal_week
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    inner join months as m on m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.id between w.rolling_start_date_id and w.last_completed_week_end_id
)
select (cal.fiscal_year || '-' || lpad(cal.fiscal_month, 2, '0') || '|' || f.loyalty_tier)::varchar as key,
    count(*) as ttl_cust, count(distinct f.mastercustomer_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC as f
inner join cal on cal.id = f.date_key
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs rows that break the grain
-- Keys     : DUPLICATE_ROWS  - TTL_CUST = rows beyond one per master x
--                              date_key x sequence x 10; DMD = exact
--                              duplicate rows x 10
--            NULL_GRAIN_KEYS - rows with a NULL grain column x 10
-- Filters  : none (full table)
-- Fails if : a single violating row for either key
-- Why      : a duplicate transaction is counted twice in tier reports
-- --------------------------------------------------------------------------
('fct_transaction_loyalty_tier__jc', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'One row per mastercustomer_id x date_key x mastercustomer_transaction_sequence. DUPLICATE_ROWS: TTL_CUST = rows beyond the grain x 10, DMD = exact duplicate rows x 10. NULL_GRAIN_KEYS: rows with a NULL grain column x 10. Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('DUPLICATE_ROWS'), ('NULL_GRAIN_KEYS')$$,
$$select 'DUPLICATE_ROWS' as key,
    (count(*) - count(distinct mastercustomer_id, date_key, mastercustomer_transaction_sequence)) * 10 as ttl_cust,
    (count(*) - count(distinct mastercustomer_id, date_key, mastercustomer_transaction_sequence, loyalty_tier, loyalty_tier_month, loyalty_tier_quarter, loyalty_tier_year, loyalty_tier_year_ly, lw_loyalty_tier)) * 10 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'NULL_GRAIN_KEYS',
    count_if(mastercustomer_id is null or date_key is null or mastercustomer_transaction_sequence is null) * 10,
    0
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC$$),

-- --------------------------------------------------------------------------
-- [3] ORPHAN DATE KEY                                            (INTEGRITY)
-- Compares : expected 0 vs fact rows whose DATE_KEY is not in
--            DIM_MARKETING_DATE
-- Key      : 'ORPHAN_DATE_KEY'
-- TTL_CUST : orphan rows x 10
-- DMD      : distinct orphan date keys x 10
-- Filters  : none (full table)
-- Fails if : a single orphan row
-- Why      : rows with an unknown date disappear from date-filtered reports
-- --------------------------------------------------------------------------
('fct_transaction_loyalty_tier__jc', 'JC', 'ORPHAN DATE KEY', 'INTEGRITY',
 'Every DATE_KEY must exist in DIM_MARKETING_DATE.ID. TTL_CUST = orphan rows x 10, DMD = distinct orphan keys x 10. Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('ORPHAN_DATE_KEY')$$,
$$select 'ORPHAN_DATE_KEY' as key, count(*) * 10 as ttl_cust, count(distinct f.date_key) * 10 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC as f
left join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = f.date_key
where d.id is null$$),

-- --------------------------------------------------------------------------
-- [4] TIER CONSISTENCY VS WEEKLY                                 (INTEGRITY)
-- Compares : expected 0 vs transactions whose tier disagrees with the weekly
--            tier fact, inside the rolling window (completed weeks)
-- Keys     : LOYALTY_TIER_MISMATCH    - LOYALTY_TIER vs the weekly tier for
--                                        the same master and fiscal week
--            LW_LOYALTY_TIER_MISMATCH - LW_LOYALTY_TIER vs the weekly tier for
--                                        fiscal week - 1 in the same fiscal
--                                        year (legacy rule: week 1 has none)
-- TTL_CUST : mismatched rows x 10 (no weekly match = 'Non-Loyalty')
-- DMD      : mismatched master customers x 10
-- Filters  : date_key between rolling_start_date_id and the last completed
--            week-end (the current-week branch uses last week's tier)
-- Fails if : a single mismatched row for either key
-- Why      : the two loyalty facts must tell the same story
-- --------------------------------------------------------------------------
('fct_transaction_loyalty_tier__jc', 'JC', 'TIER CONSISTENCY VS WEEKLY', 'INTEGRITY',
 'Inside the rolling window, LOYALTY_TIER equals the weekly tier for the same master and fiscal week, and LW_LOYALTY_TIER equals the weekly tier for fiscal week - 1 of the same year (Non-Loyalty when no match). TTL_CUST = mismatched rows x 10, DMD = mismatched masters x 10.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('LOYALTY_TIER_MISMATCH'), ('LW_LOYALTY_TIER_MISMATCH')$$,
$$with x as (
    select
        f.loyalty_tier,
        f.lw_loyalty_tier,
        f.mastercustomer_id,
        coalesce(wk.loyalty_tier, 'Non-Loyalty') as expected_tier,
        coalesce(lw.loyalty_tier, 'Non-Loyalty') as expected_lw_tier
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC as f
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c on c.id = f.date_key
    left join EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__JC as wk
        on wk.mastercustomerid = f.mastercustomer_id and wk.fiscalyear = c.fiscal_year and wk.fiscalweek = c.fiscal_week
    left join EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__JC as lw
        on lw.mastercustomerid = f.mastercustomer_id and lw.fiscalyear = c.fiscal_year and lw.fiscalweek = c.fiscal_week - 1
    where f.date_key between w.rolling_start_date_id and w.last_completed_week_end_id
)
select 'LOYALTY_TIER_MISMATCH' as key,
    count_if(loyalty_tier <> expected_tier) * 10 as ttl_cust,
    count(distinct iff(loyalty_tier <> expected_tier, mastercustomer_id, null)) * 10 as dmd
from x
union all
select 'LW_LOYALTY_TIER_MISMATCH',
    count_if(lw_loyalty_tier <> expected_lw_tier) * 10,
    count(distinct iff(lw_loyalty_tier <> expected_lw_tier, mastercustomer_id, null)) * 10
from x$$),

-- --------------------------------------------------------------------------
-- [5] TIER DOMAIN                                                (INTEGRITY)
-- Compares : expected 0 vs rows with an invalid tier value
-- Keys     : one key per tier column (LOYALTY_TIER, _MONTH, _QUARTER, _YEAR,
--            _YEAR_LY, LW_LOYALTY_TIER) - value must be Green / Navy / Gold /
--            Non-Loyalty and not NULL
--            LOYALTY_FLAG - 'Non-Loyalty' exactly when the tier is
--            'Non-Loyalty', otherwise 'Loyalty'
-- TTL_CUST : violating rows x 10
-- DMD      : distinct bad values x 10 (tier keys)
-- Filters  : none (full table)
-- Fails if : a single violating row for any key
-- Why      : unexpected tiers fall out of report filters
-- --------------------------------------------------------------------------
('fct_transaction_loyalty_tier__jc', 'JC', 'TIER DOMAIN', 'INTEGRITY',
 'Each of the six tier columns is not NULL and in (Green, Navy, Gold, Non-Loyalty); LOYALTY_FLAG is Non-Loyalty exactly when LOYALTY_TIER is Non-Loyalty, else Loyalty. TTL_CUST = violating rows x 10, DMD = distinct bad values x 10.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd
from values ('LOYALTY_TIER'), ('LOYALTY_TIER_MONTH'), ('LOYALTY_TIER_QUARTER'), ('LOYALTY_TIER_YEAR'), ('LOYALTY_TIER_YEAR_LY'), ('LW_LOYALTY_TIER'), ('LOYALTY_FLAG')$$,
$$select 'LOYALTY_TIER' as key, count_if(loyalty_tier is null or loyalty_tier not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10 as ttl_cust, count(distinct iff(loyalty_tier is null or loyalty_tier not in ('Green', 'Navy', 'Gold', 'Non-Loyalty'), coalesce(loyalty_tier, '(NULL)'), null)) * 10 as dmd from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'LOYALTY_TIER_MONTH', count_if(loyalty_tier_month is null or loyalty_tier_month not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10, count(distinct iff(loyalty_tier_month is null or loyalty_tier_month not in ('Green', 'Navy', 'Gold', 'Non-Loyalty'), coalesce(loyalty_tier_month, '(NULL)'), null)) * 10 from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'LOYALTY_TIER_QUARTER', count_if(loyalty_tier_quarter is null or loyalty_tier_quarter not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10, count(distinct iff(loyalty_tier_quarter is null or loyalty_tier_quarter not in ('Green', 'Navy', 'Gold', 'Non-Loyalty'), coalesce(loyalty_tier_quarter, '(NULL)'), null)) * 10 from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'LOYALTY_TIER_YEAR', count_if(loyalty_tier_year is null or loyalty_tier_year not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10, count(distinct iff(loyalty_tier_year is null or loyalty_tier_year not in ('Green', 'Navy', 'Gold', 'Non-Loyalty'), coalesce(loyalty_tier_year, '(NULL)'), null)) * 10 from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'LOYALTY_TIER_YEAR_LY', count_if(loyalty_tier_year_ly is null or loyalty_tier_year_ly not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10, count(distinct iff(loyalty_tier_year_ly is null or loyalty_tier_year_ly not in ('Green', 'Navy', 'Gold', 'Non-Loyalty'), coalesce(loyalty_tier_year_ly, '(NULL)'), null)) * 10 from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'LW_LOYALTY_TIER', count_if(lw_loyalty_tier is null or lw_loyalty_tier not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10, count(distinct iff(lw_loyalty_tier is null or lw_loyalty_tier not in ('Green', 'Navy', 'Gold', 'Non-Loyalty'), coalesce(lw_loyalty_tier, '(NULL)'), null)) * 10 from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC
union all
select 'LOYALTY_FLAG', count_if(loyalty_flag is null or loyalty_flag <> iff(loyalty_tier = 'Non-Loyalty', 'Non-Loyalty', 'Loyalty')) * 10, 0 from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC$$),

-- --------------------------------------------------------------------------
-- [6] FRESHNESS                                                  (FRESHNESS)
-- Compares : latest CDP transaction date vs latest DATE_KEY in the fact, both
--            measured against yesterday
-- Key      : 'LATEST_DATE_LAG_DAYS'
-- TTL_CUST : days from the latest date to yesterday (0 expected)
-- DMD      : transactions after the last completed week-end (the current-week
--            branch); staging includes master '-1' because the model's
--            current-week branch does
-- Filters  : today and future-dated rows excluded
-- Fails if : lag differs by more than 5 days, or the current-week transaction
--            count differs by more than 5
-- Why      : the current-week count is what catches a stale build quickly
-- --------------------------------------------------------------------------
('fct_transaction_loyalty_tier__jc', 'JC', 'FRESHNESS', 'FRESHNESS',
 'Days from the latest transaction date to yesterday in CDP vs in the fact (TTL_CUST), and transactions after the last completed week-end, i.e. the current-week branch (DMD). Today and future-dated rows excluded.',
$$select 'LATEST_DATE_LAG_DAYS' as key,
    datediff('day', to_date(to_char(max(ts.transactiontimestampfk)), 'YYYYMMDD'), current_date() - 1) as ttl_cust,
    count(distinct iff(ts.transactiontimestampfk > w.last_completed_week_end_id, ts.mastercustomerid || '|' || ts.transactiontimestampfk || '|' || ts.mastercustomertransactionsequence, null)) as dmd
from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY as ts
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where ts.transactiontimestampfk >= w.rolling_start_date_id
  and ts.transactiontimestampfk < to_number(to_char(current_date(), 'YYYYMMDD'))$$,
$$select 'LATEST_DATE_LAG_DAYS' as key,
    datediff('day', to_date(to_char(max(f.date_key)), 'YYYYMMDD'), current_date() - 1) as ttl_cust,
    count_if(f.date_key > w.last_completed_week_end_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_LOYALTY_TIER__JC as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w$$);
