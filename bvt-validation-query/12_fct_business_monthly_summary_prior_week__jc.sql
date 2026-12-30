/*
================================================================================
 BVT - J.Crew / Factory | File 12: fct_business_monthly_summary_prior_week__jc
 (7 checks)
--------------------------------------------------------------------------------
 Same grain as the monthly summary (brand 1 JCrew / 2 Factory, tier 6 Green,
 7 Navy, 8 Gold, 9 no tier), but each month is cut one week earlier (the last
 completed week of the month is dropped) and tiers come from the "prev" tier
 columns of the marketing loyalty fact. PRIOR_WEEK_FLAG = 1. Status type uses
 the brand status columns (STATUS_TYPE_BRAND_FISCAL_*). Unlike Madewell, the
 JC model applies no completed-week flag; data is bounded by the week cutoff.
 Physical names: NOT deployed yet. Model config (schema marketing, no alias)
 builds EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC,
 and reads FCT_BUSINESS_MONTHLY_SUMMARY__JC / FCT_TRANSACTION_BUSINESS__JC in
 the same schema; the queries fail to compile until those models are built.
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] PW MTD TYPE3 FP7                                      (RECONCILIATION)
-- Compares : prior-week month-to-date figures recomputed from the transaction
--            fact vs the prior-week summary rows (period 1, type 3, bitmask 7)
-- Key      : year-month | status type | loyalty tier | brand
-- TTL_CUST : distinct customers
-- DMD      : revenue
-- Filters  : each month cut at its highest completed fiscal week minus 1,
--            "prev" tier columns, FY >= 2024, price types 1-3 (no
--            completed-week flag: the JC model does not apply it), last-year
--            match; the current month is excluded (it is
--            replaced by the rollover - see [4])
-- Fails if : any key differs by more than 5 customers or 5 revenue
-- Why      : the core prior-week Mon Biz number
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'PW MTD TYPE3 FP7', 'RECONCILIATION',
 'Prior-week month-to-date customers and revenue (period 1, type 3, bitmask 7) recomputed from the transaction fact with each month cut one week earlier, prev tier columns and the last-year match. The current month is excluded.',
$$with current_month as (
    select max(fiscal_year) as fiscal_year, max(fiscal_month) as fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) between current_date() - 7 and current_date() and fiscal_day_of_week = 7
),
month_cutoff as (
    select fiscal_year, fiscal_month, max(fiscal_week) - 1 as prior_week
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) <= current_date() and fiscal_day_of_week = 7 and fiscal_year is not null
    group by all
),
txn as (
    select t.master_customer_key, t.status_type_brand_fiscal_month as status_type, t.brand, d.fiscal_year, d.fiscal_month,
        case d.fiscal_month
            when 1 then l.feb_prev_loyalty_tier_year_status when 2 then l.march_prev_loyalty_tier_year_status
            when 3 then l.april_prev_loyalty_tier_year_status when 4 then l.may_prev_loyalty_tier_year_status
            when 5 then l.june_prev_loyalty_tier_year_status when 6 then l.july_prev_loyalty_tier_year_status
            when 7 then l.august_prev_loyalty_tier_year_status when 8 then l.september_prev_loyalty_tier_year_status
            when 9 then l.october_prev_loyalty_tier_year_status when 10 then l.november_prev_loyalty_tier_year_status
            when 11 then l.december_prev_loyalty_tier_year_status when 12 then l.jan_prev_loyalty_tier_year_status
        end as loyalty_tier,
        t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    inner join month_cutoff as mc on mc.fiscal_year = d.fiscal_year and mc.fiscal_month = d.fiscal_month and d.fiscal_week <= mc.prior_week
    where d.fiscal_year >= 2024 and t.price_type in (1, 2, 3)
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
   and ly.loyalty_tier = cy.loyalty_tier and ly.brand = cy.brand
cross join current_month as cm
where not (cy.fiscal_year = cm.fiscal_year and cy.fiscal_month = cm.fiscal_month)$$,
$$with current_month as (
    select max(fiscal_year) as fiscal_year, max(fiscal_month) as fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) between current_date() - 7 and current_date() and fiscal_day_of_week = 7
)
select (s.fiscalyear || '-' || lpad(s.fiscalmonth, 2, '0') || '|ST' || s.c_statustypebrandfm || '|LT' || s.loyalty_tier || '|BR' || s.brand)::varchar as key,
    s.cust_count as ttl_cust, round(s.dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC as s
cross join current_month as cm
where s.period = 1 and s.type = 3 and s.factpricetype_bitmask = 7 and s.cust_count is not null
  and not (s.fiscalyear = cm.fiscal_year and s.fiscalmonth = cm.fiscal_month)$$),

-- --------------------------------------------------------------------------
-- [2] PRIOR WEEK FLAG                                            (INTEGRITY)
-- Compares : expected 0 vs rows with the wrong PRIOR_WEEK_FLAG
-- Key      : 'PRIOR_WEEK_FLAG_NOT_1'
-- TTL_CUST : prior-week rows where the flag is not 1, x 10
-- DMD      : regular-summary rows where the flag is not 0, x 10
-- Fails if : any row has the wrong flag
-- Why      : reports use the flag to tell the two summaries apart
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'PRIOR WEEK FLAG', 'INTEGRITY',
 'Every prior-week row has PRIOR_WEEK_FLAG = 1 (TTL_CUST) and every regular monthly summary row has PRIOR_WEEK_FLAG = 0 (DMD). Violations x 10; expected 0.',
$$select 'PRIOR_WEEK_FLAG_NOT_1'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'PRIOR_WEEK_FLAG_NOT_1'::varchar as key,
    10 * count_if(prior_week_flag is distinct from 1) as ttl_cust,
    10 * (select count_if(prior_week_flag is distinct from 0) from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC$$),

-- --------------------------------------------------------------------------
-- [3] PW NOT ABOVE CURRENT                                       (INTEGRITY)
-- Compares : expected 0 vs months where the prior-week figure is higher than
--            the regular summary figure
-- Key      : 'PW_EXCEEDS_CURRENT_VIOLATIONS'
-- TTL_CUST : year x month x period slices where prior-week customers exceed
--            current customers, x 10
-- DMD      : slices where prior-week revenue exceeds current revenue by more
--            than 15 (rounding allowance), x 10
-- Filters  : type 3, bitmask 7, summed across tier and status; current month
--            excluded (first-week rollover)
-- Fails if : any slice breaks the rule
-- Why      : one week less of data can never give a bigger number
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'PW NOT ABOVE CURRENT', 'INTEGRITY',
 'Per fiscal year x month x period (type 3, bitmask 7, summed across tier and status), prior-week customers and revenue are not greater than the regular summary. Current month excluded; revenue allows 15 of rounding. Violations x 10; expected 0.',
$$select 'PW_EXCEEDS_CURRENT_VIOLATIONS'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$with current_month as (
    select max(fiscal_year) as fiscal_year, max(fiscal_month) as fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) between current_date() - 7 and current_date() and fiscal_day_of_week = 7
),
pw as (
    select fiscalyear, fiscalmonth, period, sum(coalesce(cust_count, 0)) as cust_count, sum(coalesce(dmd, 0)) as dmd
    from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC
    where type = 3 and factpricetype_bitmask = 7
    group by all
),
cur as (
    select fiscalyear, fiscalmonth, period, sum(coalesce(cust_count, 0)) as cust_count, sum(coalesce(dmd, 0)) as dmd
    from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC
    where type = 3 and factpricetype_bitmask = 7
    group by all
)
select 'PW_EXCEEDS_CURRENT_VIOLATIONS'::varchar as key,
    10 * count_if(pw.cust_count > cur.cust_count) as ttl_cust,
    10 * count_if(pw.dmd > cur.dmd + 15) as dmd
from pw
inner join cur on cur.fiscalyear = pw.fiscalyear and cur.fiscalmonth = pw.fiscalmonth and cur.period = pw.period
cross join current_month as cm
where not (pw.fiscalyear = cm.fiscal_year and pw.fiscalmonth = cm.fiscal_month)$$),

-- --------------------------------------------------------------------------
-- [4] FIRST WEEK ROLLOVER                                   (RECONCILIATION)
-- Compares : the regular summary rows of the previous month vs the
--            prior-week rows of the current month, when the week just
--            completed is the first fiscal week of its month
-- Key      : full grain (year-month | status | type | brand | tier | bitmask
--            | period), month shown as the current month
-- TTL_CUST : customers
-- DMD      : revenue
-- Rules    : fiscal month 1 has no rollover; when it is not a first week both
--            sides return nothing
-- Fails if : any key differs by more than 5
-- Why      : in week 1 the prior-week view must show the whole previous month
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'FIRST WEEK ROLLOVER', 'RECONCILIATION',
 'When the completed week is the first fiscal week of its month, the prior-week rows of that month equal the regular summary rows of the previous month on the full grain. Fiscal month 1 has no rollover. Empty on both sides in other weeks.',
$$with first_week as (
    select c.fiscal_year, c.fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    where to_date(c.date) between current_date() - 7 and current_date() and c.fiscal_day_of_week = 7
      and c.fiscal_week = (select min(m.fiscal_week) from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as m where m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month)
)
select (s.fiscalyear || '-' || lpad(fw.fiscal_month, 2, '0') || '|ST' || s.c_statustypebrandfm || '|TY' || s.type || '|BR' || s.brand || '|LT' || s.loyalty_tier || '|PB' || s.factpricetype_bitmask || '|PE' || s.period)::varchar as key,
    s.cust_count as ttl_cust, round(s.dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY__JC as s
inner join first_week as fw on fw.fiscal_year = s.fiscalyear and s.fiscalmonth = fw.fiscal_month - 1$$,
$$with first_week as (
    select c.fiscal_year, c.fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c
    where to_date(c.date) between current_date() - 7 and current_date() and c.fiscal_day_of_week = 7
      and c.fiscal_week = (select min(m.fiscal_week) from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as m where m.fiscal_year = c.fiscal_year and m.fiscal_month = c.fiscal_month)
)
select (s.fiscalyear || '-' || lpad(s.fiscalmonth, 2, '0') || '|ST' || s.c_statustypebrandfm || '|TY' || s.type || '|BR' || s.brand || '|LT' || s.loyalty_tier || '|PB' || s.factpricetype_bitmask || '|PE' || s.period)::varchar as key, s.cust_count as ttl_cust, round(s.dmd, 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC as s
inner join first_week as fw on fw.fiscal_year = s.fiscalyear and fw.fiscal_month = s.fiscalmonth$$),

-- --------------------------------------------------------------------------
-- [5] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs duplicate rows on the 8-column grain
-- Key      : 'DUPLICATE_GRAIN'
-- TTL_CUST : duplicated grain keys, x 10
-- DMD      : extra rows, x 10
-- Fails if : even one duplicate exists
-- Why      : a duplicate doubles customers and revenue in the report
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'Exactly one row per fiscalyear x fiscalmonth x c_statustypebrandfm x type x brand x loyalty_tier x factpricetype_bitmask x period in the prior-week table. Violations x 10; expected 0.',
$$select 'DUPLICATE_GRAIN'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_GRAIN'::varchar as key,
    10 * count(*) as ttl_cust,
    10 * coalesce(sum(row_count - 1), 0) as dmd
from (
    select fiscalyear, fiscalmonth, c_statustypebrandfm, type, brand, loyalty_tier, factpricetype_bitmask, period, count(*) as row_count
    from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC
    group by all
    having count(*) > 1
)$$),

-- --------------------------------------------------------------------------
-- [6] DOMAIN                                                     (INTEGRITY)
-- Compares : expected 0 vs rows breaking a value rule
-- Keys     : same eleven rules as the monthly summary DOMAIN check (tier
--            6-9, brand 1-2), except DOMAIN_PRIOR_WEEK_FLAG must be 1
-- TTL_CUST : violating rows for that rule, x 10
-- DMD      : not used (0)
-- Fails if : any rule has at least one violating row
-- Why      : unexpected codes drop out of report filters
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'DOMAIN', 'INTEGRITY',
 'Eleven value rules: period 1-3, type 1-3, bitmask 1-7, fiscal month 1-12, status 1-3, tier 6-9, brand 1-2, prior_week_flag 1, fiscal year not NULL, no negative customer counts, counts NULL exactly when revenue is NULL. Violations x 10 per rule; expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd
from values ('DOMAIN_PERIOD'), ('DOMAIN_TYPE'), ('DOMAIN_FACTPRICETYPE_BITMASK'), ('DOMAIN_FISCALMONTH'), ('DOMAIN_STATUS_TYPE'),
    ('DOMAIN_LOYALTY_TIER'), ('DOMAIN_BRAND'), ('DOMAIN_PRIOR_WEEK_FLAG'), ('NULL_FISCALYEAR'), ('NEGATIVE_CUST_COUNT'), ('CUST_WITHOUT_DMD')$$,
$$with f as (
    select * from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC
)
select 'DOMAIN_PERIOD'::varchar as key, 10 * count_if(period not in (1, 2, 3) or period is null) as ttl_cust, 0 as dmd from f
union all select 'DOMAIN_TYPE', 10 * count_if(type not in (1, 2, 3) or type is null), 0 from f
union all select 'DOMAIN_FACTPRICETYPE_BITMASK', 10 * count_if(factpricetype_bitmask not between 1 and 7 or factpricetype_bitmask is null), 0 from f
union all select 'DOMAIN_FISCALMONTH', 10 * count_if(fiscalmonth not between 1 and 12 or fiscalmonth is null), 0 from f
union all select 'DOMAIN_STATUS_TYPE', 10 * count_if(c_statustypebrandfm not in (1, 2, 3) or c_statustypebrandfm is null), 0 from f
union all select 'DOMAIN_LOYALTY_TIER', 10 * count_if(loyalty_tier not between 6 and 9 or loyalty_tier is null), 0 from f
union all select 'DOMAIN_BRAND', 10 * count_if(brand not in (1, 2) or brand is null), 0 from f
union all select 'DOMAIN_PRIOR_WEEK_FLAG', 10 * count_if(prior_week_flag <> 1 or prior_week_flag is null), 0 from f
union all select 'NULL_FISCALYEAR', 10 * count_if(fiscalyear is null), 0 from f
union all select 'NEGATIVE_CUST_COUNT', 10 * count_if(cust_count < 0 or ly_cust_count < 0), 0 from f
union all select 'CUST_WITHOUT_DMD', 10 * count_if((cust_count is null) <> (dmd is null) or (ly_cust_count is null) <> (ly_dmd is null)), 0 from f$$),

-- --------------------------------------------------------------------------
-- [7] PW MTD BY BRAND                                      (RECONCILIATION)
-- Compares : the prior-week MTD recompute of [1] rolled up per brand
--            (1 JCrew, 2 Factory) vs the prior-week MTD rows summed per brand
-- Key      : year-month | brand
-- TTL_CUST : sum of slice customers across status type and tier
-- DMD      : revenue summed across status type and tier
-- Filters  : as [1] (month cut one week earlier, prev tier columns, FY >=
--            2024, price types 1-3, last-year match per slice, current month
--            excluded)
-- Fails if : any year-month x brand differs by more than 5
-- Why      : JCrew and Factory are reported separately
-- --------------------------------------------------------------------------
('fct_business_monthly_summary_prior_week__jc', 'JC', 'PW MTD BY BRAND', 'RECONCILIATION',
 'Prior-week month-to-date customers and revenue (period 1, type 3, bitmask 7) per year-month x brand (1 JCrew, 2 Factory), summed across status type and tier, recomputed with the same rules as PW MTD TYPE3 FP7. The current month is excluded.',
$$with current_month as (
    select max(fiscal_year) as fiscal_year, max(fiscal_month) as fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) between current_date() - 7 and current_date() and fiscal_day_of_week = 7
),
month_cutoff as (
    select fiscal_year, fiscal_month, max(fiscal_week) - 1 as prior_week
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) <= current_date() and fiscal_day_of_week = 7 and fiscal_year is not null
    group by all
),
txn as (
    select t.master_customer_key, t.status_type_brand_fiscal_month as status_type, t.brand, d.fiscal_year, d.fiscal_month,
        case d.fiscal_month
            when 1 then l.feb_prev_loyalty_tier_year_status when 2 then l.march_prev_loyalty_tier_year_status
            when 3 then l.april_prev_loyalty_tier_year_status when 4 then l.may_prev_loyalty_tier_year_status
            when 5 then l.june_prev_loyalty_tier_year_status when 6 then l.july_prev_loyalty_tier_year_status
            when 7 then l.august_prev_loyalty_tier_year_status when 8 then l.september_prev_loyalty_tier_year_status
            when 9 then l.october_prev_loyalty_tier_year_status when 10 then l.november_prev_loyalty_tier_year_status
            when 11 then l.december_prev_loyalty_tier_year_status when 12 then l.jan_prev_loyalty_tier_year_status
        end as loyalty_tier,
        t.sale_revenue
    from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    inner join EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l on l.loyalty_key = t.loyalty_key
    inner join EDW_MARKETING.DBT_MARKETING.DIM_MARKETING_DATE as d on d.id = t.transaction_date
    inner join month_cutoff as mc on mc.fiscal_year = d.fiscal_year and mc.fiscal_month = d.fiscal_month and d.fiscal_week <= mc.prior_week
    where d.fiscal_year >= 2024 and t.price_type in (1, 2, 3)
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
cross join current_month as cm
where not (cy.fiscal_year = cm.fiscal_year and cy.fiscal_month = cm.fiscal_month)
group by all$$,
$$with current_month as (
    select max(fiscal_year) as fiscal_year, max(fiscal_month) as fiscal_month
    from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
    where to_date(date) between current_date() - 7 and current_date() and fiscal_day_of_week = 7
)
select (s.fiscalyear || '-' || lpad(s.fiscalmonth, 2, '0') || '|BR' || s.brand)::varchar as key,
    sum(s.cust_count) as ttl_cust, round(sum(s.dmd), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_BUSINESS_MONTHLY_SUMMARY_PRIOR_WEEK__JC as s
cross join current_month as cm
where s.period = 1 and s.type = 3 and s.factpricetype_bitmask = 7 and s.cust_count is not null
  and not (s.fiscalyear = cm.fiscal_year and s.fiscalmonth = cm.fiscal_month)
group by all$$);
