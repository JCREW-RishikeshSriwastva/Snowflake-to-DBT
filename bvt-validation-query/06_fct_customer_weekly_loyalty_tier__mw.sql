/*
================================================================================
 BVT - Madewell | File 06: fct_customer_weekly_loyalty_tier__mw (7 checks)
--------------------------------------------------------------------------------
 Grain: one row per master customer x fiscal year x fiscal week (NULL master
 customers are kept by design, one row per week).
 The table is incremental with full_refresh = false (history is kept), so the
 reconciliations only cover the latest week or the last 4 completed weeks;
 the integrity checks scan the full history.
 Recompute source: INT_LOYALTY_SNAPSHOTS_MW__FILTERED_TO_WEEK_END (the raw
 snapshot source does not keep every historical week), with the model rules:
   - one row per loyalty id per week: highest tier_sort, then top_tier_name
   - inner join to the CDP customer on c_loyaltyid, left join to the master
     customer (rows without a master are kept)
   - one row per master per week: tier_sort desc, loyalty_id desc, c.id desc
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] MEMBERS BY TIER LATEST WEEK                           (RECONCILIATION)
-- Compares : members per tier for the last completed fiscal week, recomputed
--            from the weekly snapshot table + CDP customer mapping, vs the
--            fact rows of that week
-- Key      : tier name ('Insider' / 'Star' / 'Icon' / 'Icon+' / '(NULL)')
-- TTL_CUST : rows (members) in the tier
-- DMD      : rows that have a master customer (second count, no money here)
-- Filters  : the model's two tie-break rules (see header)
-- Fails if : any tier differs by more than 5 members
-- Why      : proves the latest tier counts used by loyalty reports
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'MEMBERS BY TIER LATEST WEEK', 'RECONCILIATION',
 'Members per tier for the last completed fiscal week, recomputed from INT_LOYALTY_SNAPSHOTS_MW__FILTERED_TO_WEEK_END plus the current CDP customer -> master mapping with the model tie-breaks. TTL_CUST = rows, DMD = rows with a master customer.',
$$with ranked as (
    select s.external_customer_id as loyalty_id, s.top_tier_name as loyalty_tier, s.tier_sort, s.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_LOYALTY_SNAPSHOTS_MW__FILTERED_TO_WEEK_END as s
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w on s.date = w.last_completed_week_end_date
    qualify row_number() over (partition by s.external_customer_id, s.fiscalyear, s.fiscalweek order by s.tier_sort desc nulls last, s.top_tier_name) = 1
),
tiers as (
    select r.date, r.loyalty_id, r.loyalty_tier, mc.mastercustomerid
    from ranked as r
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__CUSTOMER as c on c.c_loyaltyid = r.loyalty_id
    left join (select mastercustomerid, customerid from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__MASTERCUSTOMER where customerid is not null) as mc
        on mc.customerid = c.id
    qualify row_number() over (partition by mc.mastercustomerid, r.date order by r.tier_sort desc nulls last, r.loyalty_id desc, c.id desc) = 1
)
select coalesce(loyalty_tier, '(NULL)')::varchar as key, count(*) as ttl_cust, count(mastercustomerid) as dmd
from tiers
group by 1$$,
$$select coalesce(f.loyalty_tier, '(NULL)')::varchar as key, count(*) as ttl_cust, count(f.mastercustomerid) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW as f
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w on f.date = w.last_completed_week_end_date
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] MEMBERS BY WEEK LAST 4                                (RECONCILIATION)
-- Compares : the same recompute as [1] for each of the last 4 completed
--            fiscal week-ends vs the fact rows of those weeks
-- Key      : week-end date, e.g. '2026-12-05'
-- TTL_CUST : rows (members) in the week
-- DMD      : distinct master customers in the week
-- Fails if : any week differs by more than 5
-- Why      : catches a missing, partial or doubled weekly incremental load
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'MEMBERS BY WEEK LAST 4', 'RECONCILIATION',
 'Rows and distinct master customers for each of the last 4 completed fiscal week-ends, recomputed as in MEMBERS BY TIER LATEST WEEK. Catches a missing, partial or doubled incremental week load.',
$$with wk as (
    select c.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.fiscal_day_of_week = 7 and c.date <= w.last_completed_week_end_date
    qualify row_number() over (order by c.date desc) <= 4
),
ranked as (
    select s.external_customer_id as loyalty_id, s.top_tier_name as loyalty_tier, s.tier_sort, s.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_LOYALTY_SNAPSHOTS_MW__FILTERED_TO_WEEK_END as s
    inner join wk on s.date = wk.date
    qualify row_number() over (partition by s.external_customer_id, s.fiscalyear, s.fiscalweek order by s.tier_sort desc nulls last, s.top_tier_name) = 1
),
tiers as (
    select r.date, r.loyalty_id, r.loyalty_tier, mc.mastercustomerid
    from ranked as r
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__CUSTOMER as c on c.c_loyaltyid = r.loyalty_id
    left join (select mastercustomerid, customerid from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__MASTERCUSTOMER where customerid is not null) as mc
        on mc.customerid = c.id
    qualify row_number() over (partition by mc.mastercustomerid, r.date order by r.tier_sort desc nulls last, r.loyalty_id desc, c.id desc) = 1
)
select to_varchar(date, 'YYYY-MM-DD') as key, count(*) as ttl_cust, count(distinct mastercustomerid) as dmd
from tiers
group by 1$$,
$$with wk as (
    select c.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.fiscal_day_of_week = 7 and c.date <= w.last_completed_week_end_date
    qualify row_number() over (order by c.date desc) <= 4
)
select to_varchar(f.date, 'YYYY-MM-DD') as key, count(*) as ttl_cust, count(distinct f.mastercustomerid) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW as f
inner join wk on f.date = wk.date
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] HISTORY COMPLETENESS                                       (INTEGRITY)
-- Compares : completed fiscal week-ends since FY2024 in the calendar vs the
--            distinct week-end dates loaded in the fact
-- Key      : 'WEEKS_LOADED'
-- TTL_CUST : staging = expected weeks; fact = loaded dates that are valid
--            completed week-ends since FY2024
-- DMD      : staging = expected weeks; fact = ALL distinct dates loaded
--            (catches extra dates that are not week-ends or are in the future)
-- Fails if : more than 5 weeks are missing or extra
-- Why      : history can never be rebuilt (full_refresh = false), so a lost
--            week is lost for good
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'HISTORY COMPLETENESS', 'INTEGRITY',
 'Number of completed fiscal week-ends since FY2024 (loyalty_snapshot_start_fiscal_year) vs distinct valid week-end dates in the fact (TTL_CUST) and all distinct dates in the fact (DMD). History is never rebuilt, so missing weeks are permanent.',
$$select 'WEEKS_LOADED' as key, count(*) as ttl_cust, count(*) as dmd
from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.fiscal_day_of_week = 7 and c.fiscal_year >= 2024 and c.date <= w.last_completed_week_end_date$$,
$$with loaded as (
    select distinct date from EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW
)
select 'WEEKS_LOADED' as key, count(c.date) as ttl_cust, count(*) as dmd
from loaded as l
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
left join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    on c.date = l.date and c.fiscal_day_of_week = 7 and c.fiscal_year >= 2024 and c.date <= w.last_completed_week_end_date$$),

-- --------------------------------------------------------------------------
-- [4] FRESHNESS                                                  (FRESHNESS)
-- Compares : last completed fiscal week-end (calendar) vs the latest week
--            loaded in the fact
-- Key      : 'LATEST_WEEK'
-- TTL_CUST : days between the two dates (expected 0; one week behind = 7)
-- DMD      : the latest loaded date as YYYYMMDD
-- Fails if : the fact misses the latest week
-- Why      : shows the weekly load ran for the last completed week
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'FRESHNESS', 'FRESHNESS',
 'The latest week loaded equals the last completed fiscal week. TTL_CUST = days of lag (0 expected, one missed week = 7), DMD = latest loaded date as YYYYMMDD.',
$$select 'LATEST_WEEK' as key, 0 as ttl_cust, last_completed_week_end_id as dmd
from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS$$,
$$select 'LATEST_WEEK' as key,
    datediff('day', max(f.date), max(w.last_completed_week_end_date)) as ttl_cust,
    to_number(to_char(max(f.date), 'YYYYMMDD')) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w$$),

-- --------------------------------------------------------------------------
-- [5] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs rows that repeat the grain, full history
-- Key      : 'DUPLICATE_ROWS'
-- TTL_CUST : rows beyond one per master customer x fiscal year x fiscal week
--            (NULL masters count as one group, so one NULL row per week)
-- DMD      : rows with a NULL fiscal year, fiscal week or date
-- Fails if : more than 5 duplicate or incomplete rows
-- Why      : the append load plus the delete of remapped masters is where
--            duplicates can appear
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'DUPLICATE GRAIN', 'INTEGRITY',
 'One row per mastercustomerid x fiscalyear x fiscalweek across the full history (NULL masters treated as one group). TTL_CUST = extra rows, DMD = rows with NULL fiscal year, week or date. Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('DUPLICATE_ROWS')$$,
$$select 'DUPLICATE_ROWS' as key,
    count(*) - count(distinct coalesce(mastercustomerid, '~NULL~'), fiscalyear, fiscalweek) as ttl_cust,
    count_if(fiscalyear is null or fiscalweek is null or date is null) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW$$),

-- --------------------------------------------------------------------------
-- [6] TIER DOMAIN                                                (INTEGRITY)
-- Compares : expected 0 vs rows breaking the tier rules, full history
-- Keys     : INVALID_TIER       - tier not in Insider / Star / Icon / Icon+
--                                 (DMD = number of distinct bad values)
--            NULL_TIER          - tier is NULL
--            TIER_SORT_MISMATCH - tier_sort not equal to the macro mapping
--                                 (Insider 1, Star 2, Icon 3, Icon+ 4)
-- TTL_CUST : violating rows for that rule
-- Fails if : more than 5 violating rows for any rule
-- Note     : NULL_TIER fails today (1,073 historical rows with no tier in the
--            snapshot source) - needs a business decision
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'TIER DOMAIN', 'INTEGRITY',
 'Tier must be Insider / Star / Icon / Icon+ and not NULL, and tier_sort must match the loyalty_tier_sort macro (1-4), across the full history. Known finding: 1,073 historical NULL-tier rows.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('INVALID_TIER'), ('NULL_TIER'), ('TIER_SORT_MISMATCH')$$,
$$with f as (
    select loyalty_tier, tier_sort from EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW
)
select 'INVALID_TIER' as key,
    count_if(loyalty_tier not in ('Insider', 'Star', 'Icon', 'Icon+')) as ttl_cust,
    count(distinct iff(loyalty_tier not in ('Insider', 'Star', 'Icon', 'Icon+'), loyalty_tier, null)) as dmd
from f
union all
select 'NULL_TIER', count_if(loyalty_tier is null), 0 from f
union all
select 'TIER_SORT_MISMATCH',
    count_if(tier_sort is distinct from case loyalty_tier when 'Insider' then 1 when 'Star' then 2 when 'Icon' then 3 when 'Icon+' then 4 end),
    0
from f$$),

-- --------------------------------------------------------------------------
-- [7] NULL MASTER CUSTOMER LAST 4                           (RECONCILIATION)
-- Compares : rows with no master customer per week, recomputed as in [2],
--            vs the fact rows with NULL MASTERCUSTOMERID for the last 4 weeks
-- Key      : week-end date
-- TTL_CUST : NULL-master rows in the week (at most one by design)
-- DMD      : distinct loyalty ids on those rows
-- Fails if : any week differs by more than 5
-- Why      : these rows are kept on purpose; the check makes sure the count
--            stays what the model rules produce
-- --------------------------------------------------------------------------
('fct_customer_weekly_loyalty_tier__mw', 'MW', 'NULL MASTER CUSTOMER LAST 4', 'RECONCILIATION',
 'For each of the last 4 completed weeks, rows with no master customer in the fact vs the recompute. The model keeps these rows on purpose; because they share one ranking group there is at most one per week.',
$$with wk as (
    select c.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.fiscal_day_of_week = 7 and c.date <= w.last_completed_week_end_date
    qualify row_number() over (order by c.date desc) <= 4
),
ranked as (
    select s.external_customer_id as loyalty_id, s.top_tier_name as loyalty_tier, s.tier_sort, s.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_LOYALTY_SNAPSHOTS_MW__FILTERED_TO_WEEK_END as s
    inner join wk on s.date = wk.date
    qualify row_number() over (partition by s.external_customer_id, s.fiscalyear, s.fiscalweek order by s.tier_sort desc nulls last, s.top_tier_name) = 1
),
tiers as (
    select r.date, r.loyalty_id, r.loyalty_tier, mc.mastercustomerid
    from ranked as r
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__CUSTOMER as c on c.c_loyaltyid = r.loyalty_id
    left join (select mastercustomerid, customerid from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__MASTERCUSTOMER where customerid is not null) as mc
        on mc.customerid = c.id
    qualify row_number() over (partition by mc.mastercustomerid, r.date order by r.tier_sort desc nulls last, r.loyalty_id desc, c.id desc) = 1
)
select to_varchar(wk.date, 'YYYY-MM-DD') as key, count(t.loyalty_id) as ttl_cust, count(distinct t.loyalty_id) as dmd
from wk
left join tiers as t on t.date = wk.date and t.mastercustomerid is null
group by 1$$,
$$with wk as (
    select c.date
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
    where c.fiscal_day_of_week = 7 and c.date <= w.last_completed_week_end_date
    qualify row_number() over (order by c.date desc) <= 4
)
select to_varchar(wk.date, 'YYYY-MM-DD') as key, count(f.date) as ttl_cust, count(distinct f.loyalty_id) as dmd
from wk
left join EDW_MARKETING.DBT_MARKETING.FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW as f on f.date = wk.date and f.mastercustomerid is null
group by 1$$);
