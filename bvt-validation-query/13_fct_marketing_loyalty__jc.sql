/*
================================================================================
 BVT - J.Crew / Factory | File 13: fct_marketing_loyalty__jc (7 checks)
--------------------------------------------------------------------------------
 Grain: one row per LOYALTY_KEY with the loyalty tier status for every fiscal
 month (current and previous year). Tier codes from the model macro call
 (marketing_loyalty with tiers Green 6, Navy 7, Gold 8, no_tier 9,
 feb_else 9): 6 Green, 7 Navy, 8 Gold, 9 no tier.
 Physical name: EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC.
 Source: the legacy table EDW_MARKETING_PRD.RPT."PASSPORT MARKETING"
 (source edw_marketing_rpt_legacy.passport_marketing), joined to the calendar
 and DIM_PASSPORT_CUSTOMER as in the model.
 FCT_TRANSACTION_BUSINESS__JC (checks 5-7) is NOT deployed yet; its config
 (schema marketing, no alias) builds
 EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC, so those checks
 fail to compile until it is built.
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] LOYALTY KEYS VS SOURCE                                (RECONCILIATION)
-- Compares : loyalty keys in the legacy source RPT."PASSPORT MARKETING"
--            vs loyalty keys in FCT_MARKETING_LOYALTY__JC
-- Keys     : LOYALTY_KEY_SET - TTL_CUST = distinct keys,
--                              DMD = sum of distinct keys (catches a
--                              different key set even when counts match)
--            ROW_COUNT       - TTL_CUST = rows (one row per key expected)
-- Filters  : source keys must join to the calendar on "Transaction Date Id"
--            and to DIM_PASSPORT_CUSTOMER on "MasterCustomerId" (as the model)
-- Fails if : key count, key sum or row count differs by more than 5
-- Why      : proves no loyalty key is dropped or added by the model
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'LOYALTY KEYS VS SOURCE', 'RECONCILIATION',
 'Distinct loyalty keys and their sum in the legacy source RPT."PASSPORT MARKETING" (after the model joins to the calendar and DIM_PASSPORT_CUSTOMER) vs the fact, plus the row count (one row per key expected).',
$$with src as (
    select distinct t."Loyalty Key" as loyalty_key
    from EDW_MARKETING_PRD.RPT."PASSPORT MARKETING" as t
    inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as c on c.id = t."Transaction Date Id"
    inner join EDW_MARKETING.DBT_MARKETING.DIM_PASSPORT_CUSTOMER as m on m.customer_id = t."MasterCustomerId"
)
select 'LOYALTY_KEY_SET'::varchar as key, count(*) as ttl_cust, sum(loyalty_key) as dmd from src
union all
select 'ROW_COUNT', count(*), 0 from src$$,
$$select 'LOYALTY_KEY_SET'::varchar as key, count(distinct loyalty_key) as ttl_cust, sum(distinct loyalty_key) as dmd from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC
union all
select 'ROW_COUNT', count(*), 0 from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC$$),

-- --------------------------------------------------------------------------
-- [2] DUPLICATE LOYALTY KEY                                      (INTEGRITY)
-- Compares : expected 0 vs loyalty keys with more than one row
-- Key      : 'DUPLICATE_LOYALTY_KEY'
-- TTL_CUST : duplicated keys, x 10
-- DMD      : extra rows, x 10
-- Fails if : even one key has two rows
-- Why      : the summaries sum revenue across this join, so an extra row
--            doubles that key's revenue
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'DUPLICATE LOYALTY KEY', 'INTEGRITY',
 'Counts loyalty keys with more than one row (x 10) and the extra rows (x 10). An extra row would double that key''s revenue in the monthly summaries. Expected 0.',
$$select 'DUPLICATE_LOYALTY_KEY'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'DUPLICATE_LOYALTY_KEY'::varchar as key, 10 * count(*) as ttl_cust, 10 * coalesce(sum(row_count - 1), 0) as dmd
from (select loyalty_key, count(*) as row_count from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC group by loyalty_key having count(*) > 1)$$),

-- --------------------------------------------------------------------------
-- [3] TIER STATUS DOMAIN                                         (INTEGRITY)
-- Compares : expected 0 vs rows with an invalid tier code, per column
-- Keys     : one key per tier status column (27 columns: 12 current-year
--            months, 12 previous-year months, week, current year, previous
--            current year)
-- TTL_CUST : rows where the column is NULL or outside 6-9, x 10
-- DMD      : not used (0)
-- Fails if : any column has at least one invalid row
-- Why      : every column falls back to code 9 (no tier; the Jan column also
--            maps unknown year tiers to 9 via feb_else), so NULL or another
--            value means the tier mapping broke
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'TIER STATUS DOMAIN', 'INTEGRITY',
 'For each of the 27 tier status columns, counts rows that are NULL or outside 6-9 (6 Green, 7 Navy, 8 Gold, 9 no tier). Violations x 10 per column; expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('FEB_LOYALTY_TIER_YEAR_STATUS'), ('MARCH_LOYALTY_TIER_YEAR_STATUS'), ('APRIL_LOYALTY_TIER_YEAR_STATUS'), ('MAY_LOYALTY_TIER_YEAR_STATUS'), ('JUNE_LOYALTY_TIER_YEAR_STATUS'), ('JULY_LOYALTY_TIER_YEAR_STATUS'), ('AUGUST_LOYALTY_TIER_YEAR_STATUS'), ('SEPTEMBER_LOYALTY_TIER_YEAR_STATUS'), ('OCTOBER_LOYALTY_TIER_YEAR_STATUS'), ('NOVEMBER_LOYALTY_TIER_YEAR_STATUS'), ('DECEMBER_LOYALTY_TIER_YEAR_STATUS'), ('JAN_LOYALTY_TIER_YEAR_STATUS'), ('FEB_PREV_LOYALTY_TIER_YEAR_STATUS'), ('MARCH_PREV_LOYALTY_TIER_YEAR_STATUS'), ('APRIL_PREV_LOYALTY_TIER_YEAR_STATUS'), ('MAY_PREV_LOYALTY_TIER_YEAR_STATUS'), ('JUNE_PREV_LOYALTY_TIER_YEAR_STATUS'), ('JULY_PREV_LOYALTY_TIER_YEAR_STATUS'), ('AUGUST_PREV_LOYALTY_TIER_YEAR_STATUS'), ('SEPTEMBER_PREV_LOYALTY_TIER_YEAR_STATUS'), ('OCTOBER_PREV_LOYALTY_TIER_YEAR_STATUS'), ('NOVEMBER_PREV_LOYALTY_TIER_YEAR_STATUS'), ('DECEMBER_PREV_LOYALTY_TIER_YEAR_STATUS'), ('JAN_PREV_LOYALTY_TIER_YEAR_STATUS'), ('LOYALTY_TIER_WEEK_STATUS'), ('CURR_LOYALTY_TIER_YEAR_STATUS'), ('CURR_PREV_LOYALTY_TIER_YEAR_STATUS')$$,
$$select key::varchar as key, 10 * violations as ttl_cust, 0 as dmd
from (
    select
        count_if(feb_loyalty_tier_year_status not between 6 and 9 or feb_loyalty_tier_year_status is null) as feb_loyalty_tier_year_status,
        count_if(march_loyalty_tier_year_status not between 6 and 9 or march_loyalty_tier_year_status is null) as march_loyalty_tier_year_status,
        count_if(april_loyalty_tier_year_status not between 6 and 9 or april_loyalty_tier_year_status is null) as april_loyalty_tier_year_status,
        count_if(may_loyalty_tier_year_status not between 6 and 9 or may_loyalty_tier_year_status is null) as may_loyalty_tier_year_status,
        count_if(june_loyalty_tier_year_status not between 6 and 9 or june_loyalty_tier_year_status is null) as june_loyalty_tier_year_status,
        count_if(july_loyalty_tier_year_status not between 6 and 9 or july_loyalty_tier_year_status is null) as july_loyalty_tier_year_status,
        count_if(august_loyalty_tier_year_status not between 6 and 9 or august_loyalty_tier_year_status is null) as august_loyalty_tier_year_status,
        count_if(september_loyalty_tier_year_status not between 6 and 9 or september_loyalty_tier_year_status is null) as september_loyalty_tier_year_status,
        count_if(october_loyalty_tier_year_status not between 6 and 9 or october_loyalty_tier_year_status is null) as october_loyalty_tier_year_status,
        count_if(november_loyalty_tier_year_status not between 6 and 9 or november_loyalty_tier_year_status is null) as november_loyalty_tier_year_status,
        count_if(december_loyalty_tier_year_status not between 6 and 9 or december_loyalty_tier_year_status is null) as december_loyalty_tier_year_status,
        count_if(jan_loyalty_tier_year_status not between 6 and 9 or jan_loyalty_tier_year_status is null) as jan_loyalty_tier_year_status,
        count_if(feb_prev_loyalty_tier_year_status not between 6 and 9 or feb_prev_loyalty_tier_year_status is null) as feb_prev_loyalty_tier_year_status,
        count_if(march_prev_loyalty_tier_year_status not between 6 and 9 or march_prev_loyalty_tier_year_status is null) as march_prev_loyalty_tier_year_status,
        count_if(april_prev_loyalty_tier_year_status not between 6 and 9 or april_prev_loyalty_tier_year_status is null) as april_prev_loyalty_tier_year_status,
        count_if(may_prev_loyalty_tier_year_status not between 6 and 9 or may_prev_loyalty_tier_year_status is null) as may_prev_loyalty_tier_year_status,
        count_if(june_prev_loyalty_tier_year_status not between 6 and 9 or june_prev_loyalty_tier_year_status is null) as june_prev_loyalty_tier_year_status,
        count_if(july_prev_loyalty_tier_year_status not between 6 and 9 or july_prev_loyalty_tier_year_status is null) as july_prev_loyalty_tier_year_status,
        count_if(august_prev_loyalty_tier_year_status not between 6 and 9 or august_prev_loyalty_tier_year_status is null) as august_prev_loyalty_tier_year_status,
        count_if(september_prev_loyalty_tier_year_status not between 6 and 9 or september_prev_loyalty_tier_year_status is null) as september_prev_loyalty_tier_year_status,
        count_if(october_prev_loyalty_tier_year_status not between 6 and 9 or october_prev_loyalty_tier_year_status is null) as october_prev_loyalty_tier_year_status,
        count_if(november_prev_loyalty_tier_year_status not between 6 and 9 or november_prev_loyalty_tier_year_status is null) as november_prev_loyalty_tier_year_status,
        count_if(december_prev_loyalty_tier_year_status not between 6 and 9 or december_prev_loyalty_tier_year_status is null) as december_prev_loyalty_tier_year_status,
        count_if(jan_prev_loyalty_tier_year_status not between 6 and 9 or jan_prev_loyalty_tier_year_status is null) as jan_prev_loyalty_tier_year_status,
        count_if(loyalty_tier_week_status not between 6 and 9 or loyalty_tier_week_status is null) as loyalty_tier_week_status,
        count_if(curr_loyalty_tier_year_status not between 6 and 9 or curr_loyalty_tier_year_status is null) as curr_loyalty_tier_year_status,
        count_if(curr_prev_loyalty_tier_year_status not between 6 and 9 or curr_prev_loyalty_tier_year_status is null) as curr_prev_loyalty_tier_year_status
    from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC
) unpivot (violations for key in (feb_loyalty_tier_year_status, march_loyalty_tier_year_status, april_loyalty_tier_year_status, may_loyalty_tier_year_status, june_loyalty_tier_year_status, july_loyalty_tier_year_status, august_loyalty_tier_year_status, september_loyalty_tier_year_status, october_loyalty_tier_year_status, november_loyalty_tier_year_status, december_loyalty_tier_year_status, jan_loyalty_tier_year_status, feb_prev_loyalty_tier_year_status, march_prev_loyalty_tier_year_status, april_prev_loyalty_tier_year_status, may_prev_loyalty_tier_year_status, june_prev_loyalty_tier_year_status, july_prev_loyalty_tier_year_status, august_prev_loyalty_tier_year_status, september_prev_loyalty_tier_year_status, october_prev_loyalty_tier_year_status, november_prev_loyalty_tier_year_status, december_prev_loyalty_tier_year_status, jan_prev_loyalty_tier_year_status, loyalty_tier_week_status, curr_loyalty_tier_year_status, curr_prev_loyalty_tier_year_status))$$),

-- --------------------------------------------------------------------------
-- [4] AUGUST EQUALS JULY                                         (INTEGRITY)
-- Compares : expected 0 vs rows where the August tier differs from July
-- Keys     : AUGUST_EQUALS_JULY           - current-year columns
--            AUGUST_PREV_EQUALS_JULY_PREV - previous-year columns
-- TTL_CUST : rows where August is not equal to July (NULL-safe), x 10
-- DMD      : not used (0)
-- Fails if : any row differs
-- Why      : the legacy logic copies July into August on purpose; the model
--            keeps that rule and this check guards it
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'AUGUST EQUALS JULY', 'INTEGRITY',
 'The legacy rule kept by the model: the August tier status equals the July tier status on every row, for the current year and the previous year (NULL-safe comparison). Violations x 10; expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('AUGUST_EQUALS_JULY'), ('AUGUST_PREV_EQUALS_JULY_PREV')$$,
$$select 'AUGUST_EQUALS_JULY'::varchar as key, 10 * count_if(august_loyalty_tier_year_status is distinct from july_loyalty_tier_year_status) as ttl_cust, 0 as dmd from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC
union all
select 'AUGUST_PREV_EQUALS_JULY_PREV', 10 * count_if(august_prev_loyalty_tier_year_status is distinct from july_prev_loyalty_tier_year_status), 0 from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC$$),

-- --------------------------------------------------------------------------
-- [5] BUSINESS KEY COVERAGE                                      (INTEGRITY)
-- Compares : expected 0 vs loyalty keys in FCT_TRANSACTION_BUSINESS__JC that
--            have no row in FCT_MARKETING_LOYALTY__JC
-- Key      : 'BUSINESS_KEYS_MISSING_LOYALTY'
-- TTL_CUST : missing keys, x 10
-- DMD      : revenue on those keys (absolute value), x 10
-- Fails if : any business key is missing
-- Why      : the monthly summaries inner-join on this key, so a missing key
--            silently drops revenue from the report
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'BUSINESS KEY COVERAGE', 'INTEGRITY',
 'Every LOYALTY_KEY used in FCT_TRANSACTION_BUSINESS__JC must have a row in this fact. TTL_CUST = missing keys x 10, DMD = absolute revenue on them x 10. A missing key silently drops revenue from the summaries. Expected 0.',
$$select 'BUSINESS_KEYS_MISSING_LOYALTY'::varchar as key, 0 as ttl_cust, 0 as dmd$$,
$$select 'BUSINESS_KEYS_MISSING_LOYALTY'::varchar as key,
    10 * count(distinct t.loyalty_key) as ttl_cust,
    round(10 * coalesce(sum(abs(t.sale_revenue)), 0), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
where not exists (select 1 from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l where l.loyalty_key = t.loyalty_key)$$),

-- --------------------------------------------------------------------------
-- [6] LOYALTY KEY SEMANTIC ALIGNMENT                             (INTEGRITY)
-- Compares : number of business-fact loyalty keys vs how many of them point
--            to the SAME customer and date in the legacy source
-- Key      : 'LOYALTY_KEY_SAME_CUSTOMER_DATE'
-- TTL_CUST : staging = all distinct business loyalty keys;
--            processed = keys whose customer and transaction date match the
--            legacy "MasterCustomerId" and "Transaction Date Id"
-- DMD      : not used (0)
-- Fails if : more than 5 keys point to a different customer or date
-- Why      : the tier attached to a summary row must belong to the same
--            customer and date
-- Note     : the Madewell twin of this check fails today. The JC business
--            fact builds LOYALTY_KEY as a DENSE_RANK over customer x date, not
--            the legacy key, so the same result is likely; deactivate this row
--            (is_active = false) if the business accepts it. Not verified on
--            JC data (FCT_TRANSACTION_BUSINESS__JC is not deployed yet)
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'LOYALTY KEY SEMANTIC ALIGNMENT', 'INTEGRITY',
 'Each LOYALTY_KEY in FCT_TRANSACTION_BUSINESS__JC must point to the same customer and transaction date as in the legacy source RPT."PASSPORT MARKETING". Staging = all business keys, processed = keys that align. Likely to fail like the Madewell check (the business fact builds the key as a DENSE_RANK); unverified until the business fact is deployed.',
$$select 'LOYALTY_KEY_SAME_CUSTOMER_DATE'::varchar as key, count(distinct loyalty_key) as ttl_cust, 0 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC$$,
$$with src as (
    select distinct "Loyalty Key" as loyalty_key, "MasterCustomerId" as customer_id, "Transaction Date Id" as transaction_date
    from EDW_MARKETING_PRD.RPT."PASSPORT MARKETING"
),
biz as (
    select distinct loyalty_key, master_customer_key, transaction_date from EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC
)
select 'LOYALTY_KEY_SAME_CUSTOMER_DATE'::varchar as key, count(distinct b.loyalty_key) as ttl_cust, 0 as dmd
from biz as b
inner join src as s
    on s.loyalty_key = b.loyalty_key and s.customer_id = b.master_customer_key and s.transaction_date = b.transaction_date$$),

-- --------------------------------------------------------------------------
-- [7] BUSINESS KEY COVERAGE BY BRAND                            (INTEGRITY)
-- Compares : expected 0 vs loyalty keys in FCT_TRANSACTION_BUSINESS__JC with
--            no row in FCT_MARKETING_LOYALTY__JC, split by brand
-- Keys     : BUSINESS_KEYS_MISSING_LOYALTY|BR1 (JCrew),
--            BUSINESS_KEYS_MISSING_LOYALTY|BR2 (Factory)
-- TTL_CUST : missing keys for that brand, x 10
-- DMD      : revenue on those keys (absolute value), x 10
-- Fails if : any business key of either brand is missing
-- Why      : shows which brand loses revenue from the summaries when the
--            loyalty join drops a key
-- --------------------------------------------------------------------------
('fct_marketing_loyalty__jc', 'JC', 'BUSINESS KEY COVERAGE BY BRAND', 'INTEGRITY',
 'Per brand (1 JCrew, 2 Factory), every LOYALTY_KEY used in FCT_TRANSACTION_BUSINESS__JC must have a row in this fact. TTL_CUST = missing keys x 10, DMD = absolute revenue on them x 10. Expected 0 for both brands.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('BUSINESS_KEYS_MISSING_LOYALTY|BR1'), ('BUSINESS_KEYS_MISSING_LOYALTY|BR2')$$,
$$select ('BUSINESS_KEYS_MISSING_LOYALTY|BR' || b.column1)::varchar as key,
    10 * count(distinct t.loyalty_key) as ttl_cust,
    round(10 * coalesce(sum(abs(t.sale_revenue)), 0), 0) as dmd
from (select column1 from values (1), (2)) as b
left join EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION_BUSINESS__JC as t
    on t.brand = b.column1
   and not exists (select 1 from EDW_MARKETING.DBT_MARKETING.FCT_MARKETING_LOYALTY__JC as l where l.loyalty_key = t.loyalty_key)
group by b.column1$$);
