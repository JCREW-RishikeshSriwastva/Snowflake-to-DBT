/*
================================================================================
 BVT - J.Crew / Factory | File 11: fct_business_monthly_summary__jc (11 checks)
--------------------------------------------------------------------------------
 Grain: fiscal year x fiscal month x status type x type (1 Physical, 2 Digital,
 3 Both) x brand (1 JCrew, 2 Factory) x loyalty tier (6 Green, 7 Navy,
 8 Gold, 9 no tier) x price-set bitmask (1-7) x period (1 MTD, 2 QTD, 3 YTD).
 CUST_COUNT is a DISTINCT count, so it never adds up across slices; checks
 compare one slice at a time.
 Status type: the brand status columns (c_statustypebrandfm/fq/fy ->
 STATUS_TYPE_BRAND_FISCAL_MONTH/QUARTER/YEAR of the transaction fact).
 Recompute source: FCT_TRANSACTION_BUSINESS__JC + FCT_MARKETING_LOYALTY__JC +
 DIM_MARKETING_DATE (the loyalty-key join can only be rebuilt from these).
 The model keeps a current-year row only when the same key exists last year,
 so every recompute applies that last-year inner join too.
 Physical names: NOT deployed yet. Model config (schema marketing, no alias)
 builds EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC and
 EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC; the queries fail
 to compile until both models are built.
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] MTD TYPE3 FP7                                         (RECONCILIATION)
-- Compares : month-to-date figures recomputed from the transaction fact vs
--            the summary rows with period = 1 (MTD), type = 3 (both channels),
--            bitmask = 7 (all price types)
-- Key      : year-month | status type | loyalty tier | brand
-- TTL_CUST : distinct customers (CUST_COUNT)
-- DMD      : revenue (DMD)
-- Filters  : completed weeks only, fiscal year >= 2024, price types 1-3,
--            tier taken from the report-month tier column (FM1 = Feb ... FM12
--            = Jan), key must also exist last year
-- Fails if : any key differs by more than 5 customers or 5 revenue
-- Why      : the core Mon Biz number - monthly customers and demand
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'MTD TYPE3 FP7', 'RECONCILIATION',
 'Month-to-date customers and revenue (period 1, type 3, bitmask 7) per year-month x status x tier x brand, recomputed from the transaction fact with completed weeks, FY >= 2024, price types 1-3, report-month tier column and the last-year match.',
$$with txn as (
    select t.master_customer_key, t.status_type_brand_fiscal_month as status_type, t.brand, d.fiscal_year, d.fiscal_month,
        case d.fiscal_month
            when 1 then l.feb_loyalty_tier_year_status when 2 then l.march_loyalty_tier_year_status
            when 3 then l.april_loyalty_tier_year_status when 4 then l.may_loyalty_tier_year_status
            when 5 then l.june_loyalty_tier_year_status when 6 then l.july_loyalty_tier_year_status
            when 7 then l.august_loyalty_tier_year_status when 8 then l.september_loyalty_tier_year_status
            when 9 then l.october_loyalty_tier_year_status when 10 then l.november_loyalty_tier_year_status
            when 11 then l.december_loyalty_tier_year_status when 12 then l.jan_loyalty_tier_year_status
        end as loyalty_tier,
        t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    where d.fiscal_year >= 2024 and d.completed_week_flag = 1 and t.price_type in (1, 2, 3)
),
mtd as (
    select fiscal_year, fiscal_month, status_type, loyalty_tier, brand,
        count(distinct master_customer_key) as cust_count, sum(sale_revenue) as dmd
    from txn
    group by all
)
select (cy.fiscal_year || '-' || lpad(cy.fiscal_month, 2, '0') || '|ST' || cy.status_type || '|LT' || cy.loyalty_tier || '|BR' || cy.brand)::varchar as key,
    cy.cust_count as ttl_cust, round(cy.dmd, 0) as dmd
from mtd as cy
inner join mtd as ly
    on ly.fiscal_year = cy.fiscal_year - 1 and ly.fiscal_month = cy.fiscal_month and ly.status_type = cy.status_type
   and ly.loyalty_tier = cy.loyalty_tier and ly.brand = cy.brand$$,
$$select (fiscalyear || '-' || lpad(fiscalmonth, 2, '0') || '|ST' || c_statustypebrandfm || '|LT' || loyalty_tier || '|BR' || brand)::varchar as key,
    cust_count as ttl_cust, round(dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
where period = 1 and type = 3 and factpricetype_bitmask = 7 and cust_count is not null$$),

-- --------------------------------------------------------------------------
-- [2] MTD CHANNEL SPLIT                                     (RECONCILIATION)
-- Compares : the same MTD recompute as [1], split by channel, vs the summary
--            rows with type 1 (Physical) and type 2 (Digital)
-- Key      : year-month | channel | status type | loyalty tier | brand
-- TTL_CUST : distinct customers
-- DMD      : revenue
-- Filters  : as [1], plus channel 1 or 2; last-year match within the channel
-- Fails if : any key differs by more than 5 customers or 5 revenue
-- Why      : proves the Physical / Digital split of the summary
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'MTD CHANNEL SPLIT', 'RECONCILIATION',
 'Month-to-date customers and revenue for type 1 (Physical) and type 2 (Digital), bitmask 7, recomputed from the transaction fact channel column with the same filters as MTD TYPE3 FP7.',
$$with txn as (
    select t.master_customer_key, t.channel, t.status_type_brand_fiscal_month as status_type, t.brand, d.fiscal_year, d.fiscal_month,
        case d.fiscal_month
            when 1 then l.feb_loyalty_tier_year_status when 2 then l.march_loyalty_tier_year_status
            when 3 then l.april_loyalty_tier_year_status when 4 then l.may_loyalty_tier_year_status
            when 5 then l.june_loyalty_tier_year_status when 6 then l.july_loyalty_tier_year_status
            when 7 then l.august_loyalty_tier_year_status when 8 then l.september_loyalty_tier_year_status
            when 9 then l.october_loyalty_tier_year_status when 10 then l.november_loyalty_tier_year_status
            when 11 then l.december_loyalty_tier_year_status when 12 then l.jan_loyalty_tier_year_status
        end as loyalty_tier,
        t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    where d.fiscal_year >= 2024 and d.completed_week_flag = 1 and t.price_type in (1, 2, 3) and t.channel in (1, 2)
),
mtd as (
    select fiscal_year, fiscal_month, channel, status_type, loyalty_tier, brand,
        count(distinct master_customer_key) as cust_count, sum(sale_revenue) as dmd
    from txn
    group by all
)
select (cy.fiscal_year || '-' || lpad(cy.fiscal_month, 2, '0') || '|TY' || cy.channel || '|ST' || cy.status_type || '|LT' || cy.loyalty_tier || '|BR' || cy.brand)::varchar as key,
    cy.cust_count as ttl_cust, round(cy.dmd, 0) as dmd
from mtd as cy
inner join mtd as ly
    on ly.fiscal_year = cy.fiscal_year - 1 and ly.fiscal_month = cy.fiscal_month and ly.channel = cy.channel
   and ly.status_type = cy.status_type and ly.loyalty_tier = cy.loyalty_tier and ly.brand = cy.brand$$,
$$select (fiscalyear || '-' || lpad(fiscalmonth, 2, '0') || '|TY' || type || '|ST' || c_statustypebrandfm || '|LT' || loyalty_tier || '|BR' || brand)::varchar as key,
    cust_count as ttl_cust, round(dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
where period = 1 and type in (1, 2) and factpricetype_bitmask = 7 and cust_count is not null$$),

-- --------------------------------------------------------------------------
-- [3] YTD LATEST CLOSED MONTH                               (RECONCILIATION)
-- Compares : year-to-date figures recomputed for the newest fully closed
--            fiscal month vs the summary rows with period = 3 (YTD)
-- Key      : year-month | status type | loyalty tier | brand
-- TTL_CUST : distinct customers year-to-date
-- DMD      : revenue year-to-date
-- Filters  : all fiscal months <= the closed month in the same year, year
--            status type, tier of the report month, type 3, bitmask 7,
--            last-year match
-- Fails if : any key differs by more than 5 customers or 5 revenue
-- Why      : proves the MTD -> YTD period expansion
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'YTD LATEST CLOSED MONTH', 'RECONCILIATION',
 'Year-to-date customers and revenue (period 3, type 3, bitmask 7) for the latest fully closed fiscal month, recomputed by expanding fiscal months <= M of the same year with the year status type and report-month tier, plus the last-year match.',
$$with closed_month as (
    select fiscal_year, fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where fiscal_year is not null
    group by fiscal_year, fiscal_month
    having max(to_date(date)) <= max(last_completed_week_end_date)
    qualify row_number() over (order by fiscal_year desc, fiscal_month desc) = 1
),
txn as (
    select t.master_customer_key, t.status_type_brand_fiscal_year as status_type, t.brand, d.fiscal_year, cm.fiscal_month as report_month,
        case cm.fiscal_month
            when 1 then l.feb_loyalty_tier_year_status when 2 then l.march_loyalty_tier_year_status
            when 3 then l.april_loyalty_tier_year_status when 4 then l.may_loyalty_tier_year_status
            when 5 then l.june_loyalty_tier_year_status when 6 then l.july_loyalty_tier_year_status
            when 7 then l.august_loyalty_tier_year_status when 8 then l.september_loyalty_tier_year_status
            when 9 then l.october_loyalty_tier_year_status when 10 then l.november_loyalty_tier_year_status
            when 11 then l.december_loyalty_tier_year_status when 12 then l.jan_loyalty_tier_year_status
        end as loyalty_tier,
        t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    inner join closed_month as cm on d.fiscal_year in (cm.fiscal_year, cm.fiscal_year - 1) and d.fiscal_month <= cm.fiscal_month
    where d.fiscal_year >= 2024 and d.completed_week_flag = 1 and t.price_type in (1, 2, 3)
),
ytd as (
    select fiscal_year, report_month, status_type, loyalty_tier, brand,
        count(distinct master_customer_key) as cust_count, sum(sale_revenue) as dmd
    from txn
    group by all
)
select (cy.fiscal_year || '-' || lpad(cy.report_month, 2, '0') || '|ST' || cy.status_type || '|LT' || cy.loyalty_tier || '|BR' || cy.brand)::varchar as key,
    cy.cust_count as ttl_cust, round(cy.dmd, 0) as dmd
from ytd as cy
inner join ytd as ly
    on ly.fiscal_year = cy.fiscal_year - 1 and ly.report_month = cy.report_month and ly.status_type = cy.status_type
   and ly.loyalty_tier = cy.loyalty_tier and ly.brand = cy.brand$$,
$$with closed_month as (
    select fiscal_year, fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where fiscal_year is not null
    group by fiscal_year, fiscal_month
    having max(to_date(date)) <= max(last_completed_week_end_date)
    qualify row_number() over (order by fiscal_year desc, fiscal_month desc) = 1
)
select (s.fiscalyear || '-' || lpad(s.fiscalmonth, 2, '0') || '|ST' || s.c_statustypebrandfm || '|LT' || s.loyalty_tier || '|BR' || s.brand)::varchar as key,
    s.cust_count as ttl_cust, round(s.dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as s
inner join closed_month as cm on cm.fiscal_year = s.fiscalyear and cm.fiscal_month = s.fiscalmonth
where s.period = 3 and s.type = 3 and s.factpricetype_bitmask = 7 and s.cust_count is not null$$),

-- --------------------------------------------------------------------------
-- [4] LY EQUALS PRIOR YEAR                                       (INTEGRITY)
-- Compares : CUST_COUNT / DMD of year Y-1 vs LY_CUST_COUNT / LY_DMD stored
--            on year Y for the same full-grain key (inside the summary)
-- Key      : full grain (year-month | status | type | brand | tier | bitmask
--            | period)
-- TTL_CUST : customers (Y-1 actual vs Y last-year column)
-- DMD      : revenue (Y-1 actual vs Y last-year column)
-- Filters  : the current partial month is skipped (its LY values are
--            patched on purpose - see [10]); only keys whose Y-1 row exists
-- Fails if : any key differs by more than 5
-- Why      : proves the last-year columns show the right numbers
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'LY EQUALS PRIOR YEAR', 'INTEGRITY',
 'On the full grain, LY_CUST_COUNT / LY_DMD of year Y equal CUST_COUNT / DMD of year Y-1 for the same key. The current partial month is excluded because its LY values are patched with same-weeks-last-year figures.',
$$with patched_month as (
    select c.fiscal_year, c.fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    where to_date(c.date) = c.last_completed_week_end_date
      and c.fiscal_week <> (select max(m.fiscal_week) from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as m where m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month)
)
select (cy.fiscalyear || '-' || lpad(cy.fiscalmonth, 2, '0') || '|ST' || cy.c_statustypebrandfm || '|TY' || cy.type || '|BR' || cy.brand || '|LT' || cy.loyalty_tier || '|PB' || cy.factpricetype_bitmask || '|PE' || cy.period)::varchar as key, ly.cust_count as ttl_cust, round(ly.dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as cy
inner join EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as ly
    on ly.fiscalyear = cy.fiscalyear - 1 and ly.fiscalmonth = cy.fiscalmonth and ly.c_statustypebrandfm = cy.c_statustypebrandfm
   and ly.type = cy.type and ly.brand = cy.brand and ly.loyalty_tier = cy.loyalty_tier
   and ly.factpricetype_bitmask = cy.factpricetype_bitmask and ly.period = cy.period
where not exists (select 1 from patched_month as pm where pm.fiscal_year = cy.fiscalyear and pm.fiscal_month = cy.fiscalmonth)$$,
$$with patched_month as (
    select c.fiscal_year, c.fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    where to_date(c.date) = c.last_completed_week_end_date
      and c.fiscal_week <> (select max(m.fiscal_week) from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as m where m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month)
)
select (cy.fiscalyear || '-' || lpad(cy.fiscalmonth, 2, '0') || '|ST' || cy.c_statustypebrandfm || '|TY' || cy.type || '|BR' || cy.brand || '|LT' || cy.loyalty_tier || '|PB' || cy.factpricetype_bitmask || '|PE' || cy.period)::varchar as key, cy.ly_cust_count as ttl_cust, round(cy.ly_dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as cy
inner join EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as ly
    on ly.fiscalyear = cy.fiscalyear - 1 and ly.fiscalmonth = cy.fiscalmonth and ly.c_statustypebrandfm = cy.c_statustypebrandfm
   and ly.type = cy.type and ly.brand = cy.brand and ly.loyalty_tier = cy.loyalty_tier
   and ly.factpricetype_bitmask = cy.factpricetype_bitmask and ly.period = cy.period
where not exists (select 1 from patched_month as pm where pm.fiscal_year = cy.fiscalyear and pm.fiscal_month = cy.fiscalmonth)$$),

-- --------------------------------------------------------------------------
-- [5] TYPE3 EQUALS TYPE1 PLUS TYPE2                              (INTEGRITY)
-- Compares : revenue of Physical + Digital vs revenue of Both, per key
--            without type (inside the summary)
-- Key      : year-month | status | brand | tier | bitmask | period
-- TTL_CUST : how far type-3 customers fall outside the valid range
--            max(type1, type2) <= type3 <= type1 + type2 (expected 0)
-- DMD      : staging = type1 + type2 revenue; processed = type3 revenue
-- Filters  : only keys where all three type rows exist
-- Fails if : revenue differs by more than 5, or customers are out of range
-- Why      : proves the channel total is consistent with its parts
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'TYPE3 EQUALS TYPE1 PLUS TYPE2', 'INTEGRITY',
 'For every key without type: type 3 revenue equals type 1 + type 2 revenue, and type 3 customers lie between max(type1, type2) and type1 + type2 (distinct counts). Only keys where all three type rows exist.',
$$select (fiscalyear || '-' || lpad(fiscalmonth, 2, '0') || '|ST' || c_statustypebrandfm || '|BR' || brand || '|LT' || loyalty_tier || '|PB' || factpricetype_bitmask || '|PE' || period)::varchar as key, 0 as ttl_cust, round(sum(iff(type in (1, 2), coalesce(dmd, 0), 0)), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
group by all
having count_if(type = 1) = 1 and count_if(type = 2) = 1 and count_if(type = 3) = 1$$,
$$select (fiscalyear || '-' || lpad(fiscalmonth, 2, '0') || '|ST' || c_statustypebrandfm || '|BR' || brand || '|LT' || loyalty_tier || '|PB' || factpricetype_bitmask || '|PE' || period)::varchar as key,
    greatest(0, greatest(max(iff(type = 1, coalesce(cust_count, 0), 0)), max(iff(type = 2, coalesce(cust_count, 0), 0))) - max(iff(type = 3, coalesce(cust_count, 0), 0)))
      + greatest(0, max(iff(type = 3, coalesce(cust_count, 0), 0)) - sum(iff(type in (1, 2), coalesce(cust_count, 0), 0))) as ttl_cust,
    round(sum(iff(type = 3, coalesce(dmd, 0), 0)), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
group by all
having count_if(type = 1) = 1 and count_if(type = 2) = 1 and count_if(type = 3) = 1$$),

-- --------------------------------------------------------------------------
-- [6] PERIOD MONOTONIC                                           (INTEGRITY)
-- Compares : expected 0 vs slices where YTD < QTD or QTD < MTD
-- Key      : 'PERIOD_MONOTONIC_VIOLATIONS'
-- TTL_CUST : slices breaking the rule for customers, x 10
-- DMD      : slices breaking the rule for revenue, x 10
-- Rules    : summed across status types; revenue may be up to 3 lower per
--            step to allow per-row rounding
-- Fails if : any slice breaks the rule
-- Why      : year-to-date can never be smaller than quarter or month to date
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'PERIOD MONOTONIC', 'INTEGRITY',
 'Counts year x month x type x brand x tier x bitmask slices where YTD < QTD or QTD < MTD, for customers and revenue (summed across status types; revenue allows 3 of rounding per step). Violations x 10; expected 0.',
$$select 'PERIOD_MONOTONIC_VIOLATIONS'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$with by_period as (
    select fiscalyear, fiscalmonth, type, brand, loyalty_tier, factpricetype_bitmask,
        sum(iff(period = 1, coalesce(cust_count, 0), 0)) as mtd_cust,
        sum(iff(period = 2, coalesce(cust_count, 0), 0)) as qtd_cust,
        sum(iff(period = 3, coalesce(cust_count, 0), 0)) as ytd_cust,
        sum(iff(period = 1, coalesce(dmd, 0), 0)) as mtd_dmd,
        sum(iff(period = 2, coalesce(dmd, 0), 0)) as qtd_dmd,
        sum(iff(period = 3, coalesce(dmd, 0), 0)) as ytd_dmd
    from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
    group by all
)
select 'PERIOD_MONOTONIC_VIOLATIONS'::varchar as key,
    10 * count_if(ytd_cust < qtd_cust or qtd_cust < mtd_cust) as ttl_cust,
    10 * count_if(ytd_dmd < qtd_dmd - 3 or qtd_dmd < mtd_dmd - 3) as dmd
from by_period$$),

-- --------------------------------------------------------------------------
-- [7] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs duplicate rows on the 8-column grain
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : duplicated grain keys, x 10
-- DMD      : extra rows, x 10
-- Fails if : even one duplicate exists
-- Why      : a duplicate doubles customers and revenue in the report
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'Exactly one row per fiscalyear x fiscalmonth x c_statustypebrandfm x type x brand x loyalty_tier x factpricetype_bitmask x period. TTL_CUST = duplicated keys x 10, DMD = extra rows x 10; expected 0.',
$$select 'DUPLICATE_GRAIN'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN'::varchar as key,
    10 * count(*) as ttl_cust,
    10 * coalesce(sum(row_count - 1), 0) as dmd
from (
    select fiscalyear, fiscalmonth, c_statustypebrandfm, type, brand, loyalty_tier, factpricetype_bitmask, period, count(*) as row_count
    from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
    group by all
    having count(*) > 1
)$$),

-- --------------------------------------------------------------------------
-- [8] DOMAIN                                                     (INTEGRITY)
-- Compares : expected 0 vs rows breaking a value rule
-- Keys     : DOMAIN_PERIOD (1-3), DOMAIN_TYPE (1-3), DOMAIN_FACTPRICETYPE_
--            BITMASK (1-7), DOMAIN_FISCALMONTH (1-12), DOMAIN_STATUS_TYPE
--            (1-3), DOMAIN_LOYALTY_TIER (6-9, 9 = no tier), DOMAIN_BRAND (1-2),
--            DOMAIN_PRIOR_WEEK_FLAG (0), NULL_FISCALYEAR, NEGATIVE_CUST_COUNT,
--            CUST_WITHOUT_DMD (a count is NULL exactly when its revenue is NULL)
-- TTL_CUST : violating rows for that rule, x 10
-- DMD      : not used (0)
-- Rules    : negative revenue is allowed (returns)
-- Fails if : any rule has at least one violating row
-- Why      : unexpected codes drop out of report filters
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'DOMAIN', 'INTEGRITY',
 'Eleven value rules: period 1-3, type 1-3, bitmask 1-7, fiscal month 1-12, status 1-3, tier 6-9, brand 1-2, prior_week_flag 0, fiscal year not NULL, no negative customer counts, counts NULL exactly when revenue is NULL. Violations x 10 per rule; expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd
from values ('DOMAIN_PERIOD'), ('DOMAIN_TYPE'), ('DOMAIN_FACTPRICETYPE_BITMASK'), ('DOMAIN_FISCALMONTH'), ('DOMAIN_STATUS_TYPE'),
    ('DOMAIN_LOYALTY_TIER'), ('DOMAIN_BRAND'), ('DOMAIN_PRIOR_WEEK_FLAG'), ('NULL_FISCALYEAR'), ('NEGATIVE_CUST_COUNT'), ('CUST_WITHOUT_DMD')$$,
$$with f as (
    select * from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
)
select 'DOMAIN_PERIOD'::varchar as key, 10 * count_if(period not in (1, 2, 3) or period is null) as ttl_cust, 0 as dmd from f
union all select 'DOMAIN_TYPE', 10 * count_if(type not in (1, 2, 3) or type is null), 0 from f
union all select 'DOMAIN_FACTPRICETYPE_BITMASK', 10 * count_if(factpricetype_bitmask not between 1 and 7 or factpricetype_bitmask is null), 0 from f
union all select 'DOMAIN_FISCALMONTH', 10 * count_if(fiscalmonth not between 1 and 12 or fiscalmonth is null), 0 from f
union all select 'DOMAIN_STATUS_TYPE', 10 * count_if(c_statustypebrandfm not in (1, 2, 3) or c_statustypebrandfm is null), 0 from f
union all select 'DOMAIN_LOYALTY_TIER', 10 * count_if(loyalty_tier not between 6 and 9 or loyalty_tier is null), 0 from f
union all select 'DOMAIN_BRAND', 10 * count_if(brand not in (1, 2) or brand is null), 0 from f
union all select 'DOMAIN_PRIOR_WEEK_FLAG', 10 * count_if(prior_week_flag <> 0 or prior_week_flag is null), 0 from f
union all select 'NULL_FISCALYEAR', 10 * count_if(fiscalyear is null), 0 from f
union all select 'NEGATIVE_CUST_COUNT', 10 * count_if(cust_count < 0 or ly_cust_count < 0), 0 from f
union all select 'CUST_WITHOUT_DMD', 10 * count_if((cust_count is null) <> (dmd is null) or (ly_cust_count is null) <> (ly_dmd is null)), 0 from f$$),

-- --------------------------------------------------------------------------
-- [9] FRESHNESS LATEST MONTH                                     (FRESHNESS)
-- Compares : fiscal month of the last completed week (calendar) vs the latest
--            fiscal month with MTD rows in the summary
-- Key      : 'LATEST_MTD_FISCAL_MONTH'
-- TTL_CUST : month as (year x 12 + month) x 10, so one month behind = 10
-- DMD      : 10 if that month has positive type-3 / bitmask-7 revenue
-- Fails if : the summary is one month or more behind, or the month is empty
-- Why      : shows the summary was refreshed up to the latest week
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'FRESHNESS LATEST MONTH', 'FRESHNESS',
 'The latest fiscal month with MTD rows equals the fiscal month of the last completed week, and that month has positive type-3 / bitmask-7 revenue. Month encoded as 10 x (year x 12 + month).',
$$with latest_week as (
    select max(fiscal_year * 12 + fiscal_month) as fiscal_month_seq
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) = last_completed_week_end_date
)
select 'LATEST_MTD_FISCAL_MONTH'::varchar as key, 10 * fiscal_month_seq as ttl_cust, 10 as dmd
from latest_week$$,
$$select 'LATEST_MTD_FISCAL_MONTH'::varchar as key,
    10 * max(fiscalyear * 12 + fiscalmonth) as ttl_cust,
    10 * max(iff(dmd > 0, 1, 0)) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
where period = 1 and type = 3 and factpricetype_bitmask = 7 and cust_count is not null
  and fiscalyear * 12 + fiscalmonth = (select max(fiscalyear * 12 + fiscalmonth) from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC where period = 1 and cust_count is not null)$$),

-- --------------------------------------------------------------------------
-- [10] PARTIAL MONTH LY PATCH                               (RECONCILIATION)
-- Compares : last year's same month up to the same fiscal week, recomputed
--            from the transaction fact, vs LY_CUST_COUNT / LY_DMD of the
--            current partial month (MTD, type 3, bitmask 7)
-- Key      : year-month | status type | loyalty tier | brand
-- TTL_CUST : last-year customers up to the same week
-- DMD      : last-year revenue up to the same week
-- Filters  : current-year tier column, no completed-week filter (mirrors the
--            model); returns nothing on both sides when the month is complete
-- Fails if : any key differs by more than 5
-- Why      : a partial month must be compared with the same weeks last year
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'PARTIAL MONTH LY PATCH', 'RECONCILIATION',
 'When the current month is partial, its LY_CUST_COUNT / LY_DMD (MTD, type 3, bitmask 7) equal last year''s same month up to the same fiscal week, recomputed with the current-year tier column. Both sides are empty when the month is complete.',
$$with current_period as (
    select c.fiscal_year, c.fiscal_month, c.fiscal_week
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    where to_date(c.date) = c.last_completed_week_end_date
      and c.fiscal_week <> (select max(m.fiscal_week) from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as m where m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month)
),
txn as (
    select t.master_customer_key, t.status_type_brand_fiscal_month as status_type, t.brand, cp.fiscal_year, cp.fiscal_month,
        l.curr_loyalty_tier_year_status as loyalty_tier, t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    inner join current_period as cp
        on d.fiscal_year = cp.fiscal_year - 1 and d.fiscal_month = cp.fiscal_month and d.fiscal_week <= cp.fiscal_week
    where t.price_type in (1, 2, 3)
)
select (fiscal_year || '-' || lpad(fiscal_month, 2, '0') || '|ST' || status_type || '|LT' || loyalty_tier || '|BR' || brand)::varchar as key,
    count(distinct master_customer_key) as ttl_cust, round(sum(sale_revenue), 0) as dmd
from txn
group by all$$,
$$with current_period as (
    select c.fiscal_year, c.fiscal_month, c.fiscal_week
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    where to_date(c.date) = c.last_completed_week_end_date
      and c.fiscal_week <> (select max(m.fiscal_week) from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as m where m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month)
)
select (s.fiscalyear || '-' || lpad(s.fiscalmonth, 2, '0') || '|ST' || s.c_statustypebrandfm || '|LT' || s.loyalty_tier || '|BR' || s.brand)::varchar as key,
    s.ly_cust_count as ttl_cust, round(s.ly_dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as s
inner join current_period as cp on cp.fiscal_year = s.fiscalyear and cp.fiscal_month = s.fiscalmonth
where s.period = 1 and s.type = 3 and s.factpricetype_bitmask = 7 and s.ly_dmd is not null$$),

-- --------------------------------------------------------------------------
-- [11] MTD BY BRAND                                        (RECONCILIATION)
-- Compares : the MTD recompute of [1] rolled up per brand (1 JCrew,
--            2 Factory) vs the summary MTD rows summed per brand
-- Key      : year-month | brand
-- TTL_CUST : sum of slice customers across status type and tier
-- DMD      : revenue summed across status type and tier
-- Filters  : as [1] (period 1, type 3, bitmask 7, completed weeks, FY >=
--            2024, price types 1-3, last-year match per slice)
-- Fails if : any year-month x brand differs by more than 5
-- Why      : JCrew and Factory are reported separately; a brand mapping slip
--            moves revenue from one brand to the other
-- --------------------------------------------------------------------------
('fct_business_monthly_summary__jc', 'JC', 'MTD BY BRAND', 'RECONCILIATION',
 'Month-to-date customers and revenue (period 1, type 3, bitmask 7) per year-month x brand (1 JCrew, 2 Factory), summed across status type and tier, recomputed from the transaction fact with the same filters and last-year match as MTD TYPE3 FP7.',
$$with txn as (
    select t.master_customer_key, t.status_type_brand_fiscal_month as status_type, t.brand, d.fiscal_year, d.fiscal_month,
        case d.fiscal_month
            when 1 then l.feb_loyalty_tier_year_status when 2 then l.march_loyalty_tier_year_status
            when 3 then l.april_loyalty_tier_year_status when 4 then l.may_loyalty_tier_year_status
            when 5 then l.june_loyalty_tier_year_status when 6 then l.july_loyalty_tier_year_status
            when 7 then l.august_loyalty_tier_year_status when 8 then l.september_loyalty_tier_year_status
            when 9 then l.october_loyalty_tier_year_status when 10 then l.november_loyalty_tier_year_status
            when 11 then l.december_loyalty_tier_year_status when 12 then l.jan_loyalty_tier_year_status
        end as loyalty_tier,
        t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    where d.fiscal_year >= 2024 and d.completed_week_flag = 1 and t.price_type in (1, 2, 3)
),
mtd as (
    select fiscal_year, fiscal_month, status_type, loyalty_tier, brand,
        count(distinct master_customer_key) as cust_count, sum(sale_revenue) as dmd
    from txn
    group by all
)
select (cy.fiscal_year || '-' || lpad(cy.fiscal_month, 2, '0') || '|BR' || cy.brand)::varchar as key,
    sum(cy.cust_count) as ttl_cust, round(sum(round(cy.dmd, 0)), 0) as dmd
from mtd as cy
inner join mtd as ly
    on ly.fiscal_year = cy.fiscal_year - 1 and ly.fiscal_month = cy.fiscal_month and ly.status_type = cy.status_type
   and ly.loyalty_tier = cy.loyalty_tier and ly.brand = cy.brand
group by all$$,
$$select (fiscalyear || '-' || lpad(fiscalmonth, 2, '0') || '|BR' || brand)::varchar as key,
    sum(cust_count) as ttl_cust, round(sum(dmd), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
where period = 1 and type = 3 and factpricetype_bitmask = 7 and cust_count is not null
group by all$$);
