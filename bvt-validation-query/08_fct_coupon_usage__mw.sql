/*
================================================================================
 BVT - Madewell | File 08: fct_coupon_usage__mw (9 checks)
--------------------------------------------------------------------------------
 The fact is a UNION of three populations:
   branch 1 - coupons used after the cut-over (loyalty events with an order)
   branch 2 - coupons used before the cut-over (T_LOY_TRANS_REWARDS,
              order date <= legacy_loyalty_reward_cutoff = '20230803')
   branch 3 - coupons used but with no transaction
 Coupon staging is deduplicated with SELECT DISTINCT, as in the model, and
 needs a redeemed date that exists in the calendar (the model inner-joins the
 issue calendar).
 Window: rolling_start_date_id (start of FY-2) through yesterday.
 Access: EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY must be granted
 to the role that runs the BVT (checks [4], [5], [8] read it).
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] ISSUED BY MONTH                                       (RECONCILIATION)
-- Compares : coupons issued per month in loyalty staging (STG_LOYALTY_MW__
--            COUPONS) vs FCT_COUPON_USAGE__MW
-- Key      : issue month YYYYMM (from REDEEMED_AT = the model ISSUE_DATE_ID)
-- TTL_CUST : distinct coupon codes
-- DMD      : distinct loyalty coupon ids
-- Filters  : issued on or after the rolling-window start and before today
-- Fails if : any month differs by more than 5
-- Why      : proves every issued coupon reaches the fact
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'ISSUED BY MONTH', 'RECONCILIATION',
 'Coupons issued per issue month (REDEEMED_AT, the model ISSUE_DATE_ID) in the rolling window up to yesterday: distinct codes (TTL_CUST) and distinct loyalty coupon ids (DMD), staging vs fact.',
$$with coupons as (
    select distinct code, pos_code, status, loyalty_coupon_id, external_customer_id, loyalty_customer_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__COUPONS
)
select left(c.redeemed_date_id, 6)::varchar as key, count(distinct c.code) as ttl_cust, count(distinct c.loyalty_coupon_id) as dmd
from coupons as c
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as cal on cal.id = c.redeemed_date_id
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.redeemed_date_id >= w.rolling_start_date_id and cal.date < current_date()
group by 1$$,
$$select left(f.issue_date_id, 6)::varchar as key, count(distinct f.code) as ttl_cust, count(distinct f.loyalty_coupon_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where f.issue_date_id >= w.rolling_start_date_id and f.issue_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] ISSUED BY STATUS                                      (RECONCILIATION)
-- Compares : same coupon population as [1], grouped by coupon status
-- Key      : coupon status ('used' / 'redeemed' / 'expired' / 'invalid' /
--            'reissued' / '(NULL)')
-- TTL_CUST : distinct coupon codes
-- DMD      : distinct loyalty coupon ids
-- Filters  : same as [1]
-- Fails if : any status differs by more than 5
-- Why      : proves coupon status is carried correctly
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'ISSUED BY STATUS', 'RECONCILIATION',
 'Same population as ISSUED BY MONTH grouped by coupon status: distinct codes (TTL_CUST) and distinct loyalty coupon ids (DMD), staging vs fact.',
$$with coupons as (
    select distinct code, pos_code, status, loyalty_coupon_id, external_customer_id, loyalty_customer_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__COUPONS
)
select coalesce(c.status, '(NULL)')::varchar as key, count(distinct c.code) as ttl_cust, count(distinct c.loyalty_coupon_id) as dmd
from coupons as c
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as cal on cal.id = c.redeemed_date_id
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.redeemed_date_id >= w.rolling_start_date_id and cal.date < current_date()
group by 1$$,
$$select coalesce(f.status, '(NULL)')::varchar as key, count(distinct f.code) as ttl_cust, count(distinct f.loyalty_coupon_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where f.issue_date_id >= w.rolling_start_date_id and f.issue_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] USED BY MONTH                                         (RECONCILIATION)
-- Compares : coupons used per month (USED_AT) in staging vs the fact
-- Key      : used month YYYYMM
-- TTL_CUST : distinct coupon codes
-- DMD      : distinct loyalty coupon ids
-- Filters  : used on or after the rolling-window start and before today;
--            only coupons with a valid issue date on both sides
-- Fails if : any month differs by more than 5
-- Why      : coupon redemption reports are built on the used month
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'USED BY MONTH', 'RECONCILIATION',
 'Coupons used per month of USED_AT in the rolling window up to yesterday, limited to coupons with a valid issue date on both sides: distinct codes (TTL_CUST) and distinct loyalty coupon ids (DMD).',
$$with coupons as (
    select distinct code, pos_code, status, loyalty_coupon_id, external_customer_id, loyalty_customer_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__COUPONS
)
select left(c.used_date_id, 6)::varchar as key, count(distinct c.code) as ttl_cust, count(distinct c.loyalty_coupon_id) as dmd
from coupons as c
inner join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED as cal on cal.id = c.redeemed_date_id
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.used_date_id >= w.rolling_start_date_id and c.used_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$,
$$select left(f.used_date_id, 6)::varchar as key, count(distinct f.code) as ttl_cust, count(distinct f.loyalty_coupon_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where f.issue_date_id is not null
  and f.used_date_id >= w.rolling_start_date_id and f.used_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] DEMAND BY TRANSACTION MONTH                           (RECONCILIATION)
-- Compares : coupon demand recomputed from loyalty events + coupons + CDP
--            transactions (branch 1, after the cut-over) vs DMD_UNITS /
--            DMD_REVENUE in the fact, for the last 3 complete calendar months
-- Key      : transaction month YYYYMM (event TRANSACTION_DATE, the model
--            TRANSACTION_DATE_ID)
-- TTL_CUST : units bought with the coupon (rounded sum of quantity)
-- DMD      : demand revenue (rounded sum of sale revenue)
-- Filters  : purchase events with an order id; reward codes and offer / POS
--            codes paired by position; demand = Shipped / Demand transactions
--            with timestamp >= 20210904 (coupon_demand_start_date_id_mw),
--            matched on order id and loyalty id (substr(c_loyaltyflag, 5));
--            store must exist in DIM_ORGANIZATION_SUMMARY
-- Fails if : any month differs by more than 5 units or 5 revenue
-- Why      : the coupon revenue KPI of the Reward Analysis report
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'DEMAND BY TRANSACTION MONTH', 'RECONCILIATION',
 'Post-cut-over coupon demand for the last 3 complete calendar months, recomputed from loyalty purchase events, coupons and Shipped / Demand CDP transactions (timestamp >= 20210904, matched on order and loyalty id). TTL_CUST = units, DMD = revenue.',
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
),
events as (
    select e.*
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__EVENTS as e
    cross join bounds as b
    where e.order_id is not null and e.type = 'purchase'
      and to_number(to_char(e.transaction_date::date, 'YYYYMMDD')) between b.start_id and b.end_id
),
reward_events as (
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, e.transaction_date,
           trim(t.value) as reward_code, null::varchar as pos_code
    from events as e, lateral split_to_table(e.reward_code, ',') as t
    where e.reward_code is not null
    union
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, e.transaction_date,
           trim(t.value), trim(l.value)
    from events as e, lateral split_to_table(e.offers_redeemed, ',') as t, lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index and trim(t.value) is not null
),
coupons as (
    select distinct code, pos_code, status, loyalty_coupon_id, redeemed_at, used_at, external_customer_id, loyalty_customer_id, expires_at
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__COUPONS
),
demand as (
    select ts.transactionid,
           substr(ts.c_loyaltyflag, 5) as loyalty_id,
           sum(ts.salerevenue) as salerevenue,
           sum(ts.quantity) as quantity
    from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY as ts
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__CUSTOMERSUMMARY as cs on cs.mastercustomerid = ts.mastercustomerid
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__ORGANIZATIONSUMMARY as o on o.id = ts.organizationid
    inner join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as oo on oo.organizationid = ts.organizationid
    where ts.subtype in ('Shipped', 'Demand') and ts.transactiontimestampfk >= 20210904
    group by all
)
select to_varchar(r.transaction_date::date, 'YYYYMM') as key,
       round(sum(d.quantity), 0) as ttl_cust,
       round(sum(d.salerevenue), 0) as dmd
from reward_events as r
left join coupons as c
    on c.loyalty_customer_id = r.loyalty_customer_id and c.external_customer_id = r.external_customer_id and c.code = r.reward_code
inner join demand as d on d.transactionid = r.order_id and d.loyalty_id = r.external_customer_id
group by 1$$,
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
)
select left(f.transaction_date_id, 6)::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
cross join bounds as b
where f.transaction_date_id between b.start_id and b.end_id and f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [5] DEMAND BY CHANNEL AND STATUS TYPE                     (RECONCILIATION)
-- Compares : the same demand recompute as [4], split by channel and customer
--            status (legacy BY CHANNEL and BY STATUS TYPE dimensions)
-- Key      : channel | status type, e.g. 'Direct|2'
--            (Digital store -> Direct, Physical -> Retail;
--             New 1, Continuing 2, Reactivated 3)
-- TTL_CUST : units
-- DMD      : demand revenue
-- Filters  : same as [4]
-- Fails if : any key differs by more than 5
-- Why      : proves the channel and status mapping of coupon demand
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'DEMAND BY CHANNEL AND STATUS TYPE', 'RECONCILIATION',
 'Same recompute as DEMAND BY TRANSACTION MONTH keyed by distribution channel (Digital -> Direct, Physical -> Retail) and status type (New 1, Continuing 2, Reactivated 3). TTL_CUST = units, DMD = revenue.',
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
),
events as (
    select e.*
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__EVENTS as e
    cross join bounds as b
    where e.order_id is not null and e.type = 'purchase'
      and to_number(to_char(e.transaction_date::date, 'YYYYMMDD')) between b.start_id and b.end_id
),
reward_events as (
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, e.transaction_date,
           trim(t.value) as reward_code, null::varchar as pos_code
    from events as e, lateral split_to_table(e.reward_code, ',') as t
    where e.reward_code is not null
    union
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, e.transaction_date,
           trim(t.value), trim(l.value)
    from events as e, lateral split_to_table(e.offers_redeemed, ',') as t, lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index and trim(t.value) is not null
),
coupons as (
    select distinct code, pos_code, status, loyalty_coupon_id, redeemed_at, used_at, external_customer_id, loyalty_customer_id, expires_at
    from EDW_MARKETING.DBT_STG_LOYALTY_MW.STG_LOYALTY_MW__COUPONS
),
demand as (
    select ts.transactionid,
           substr(ts.c_loyaltyflag, 5) as loyalty_id,
           case when o.type = 'Digital' then 'Direct' when o.type = 'Physical' then 'Retail' end as channel,
           case ts.c_statustype when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
           sum(ts.salerevenue) as salerevenue,
           sum(ts.quantity) as quantity
    from EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__TRANSACTIONSUMMARY as ts
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__CUSTOMERSUMMARY as cs on cs.mastercustomerid = ts.mastercustomerid
    inner join EDW_MARKETING.DBT_STG_CDP_MW.STG_CDP_MW__ORGANIZATIONSUMMARY as o on o.id = ts.organizationid
    inner join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as oo on oo.organizationid = ts.organizationid
    where ts.subtype in ('Shipped', 'Demand') and ts.transactiontimestampfk >= 20210904
    group by all
)
select (coalesce(d.channel, '(NULL)') || '|' || coalesce(to_varchar(d.status_type), '(NULL)'))::varchar as key,
       round(sum(d.quantity), 0) as ttl_cust,
       round(sum(d.salerevenue), 0) as dmd
from reward_events as r
left join coupons as c
    on c.loyalty_customer_id = r.loyalty_customer_id and c.external_customer_id = r.external_customer_id and c.code = r.reward_code
inner join demand as d on d.transactionid = r.order_id and d.loyalty_id = r.external_customer_id
group by 1$$,
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
)
select (coalesce(f.distribution_channel, '(NULL)') || '|' || coalesce(to_varchar(f.status_type), '(NULL)'))::varchar as key,
       round(sum(f.dmd_units), 0) as ttl_cust,
       round(sum(f.dmd_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
cross join bounds as b
where f.transaction_date_id between b.start_id and b.end_id and f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [6] BRANCH DISJOINT                                            (INTEGRITY)
-- Compares : expected 0 vs coupon codes that appear in more than one branch
-- Keys     : NO_TXN_BRANCH_OVERLAP    - codes with a branch-3 shaped row
--                                        (no transaction, store, brand or
--                                        demand) AND a row with a transaction
--                                        (pre-cut-over codes excluded)
--            PRE_POST_CUTOVER_OVERLAP - codes in the pre-cut-over rewards list
--                                        (order date <= 20230803) that also
--                                        have a post-cut-over row
-- TTL_CUST : overlapping codes
-- DMD      : not used (0)
-- Fails if : more than 5 overlapping codes for either key
-- Note     : PRE_POST_CUTOVER_OVERLAP fails today (204,624 codes): branch 2
--            matches on the code only, so reused codes pick up old rewards.
--            Inherited from legacy - needs a business decision
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'BRANCH DISJOINT', 'INTEGRITY',
 'The three coupon populations must not share codes. NO_TXN_BRANCH_OVERLAP: codes with a transaction-less row and a transaction row. PRE_POST_CUTOVER_OVERLAP: pre-cut-over reward codes that also have a post-cut-over row. Known legacy finding on the second key.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('NO_TXN_BRANCH_OVERLAP'), ('PRE_POST_CUTOVER_OVERLAP')$$,
$$with pre_cutover_codes as (
    select distinct lower(rewards) as code_lc
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__TRANS_REWARDS
    where orderdate <= '20230803'
),
by_code as (
    select
        f.code,
        count_if(f.transaction_id is not null) as txn_rows,
        count_if(f.transaction_date_id > 20230803) as post_cutover_rows,
        count_if(f.transaction_id is null and f.redemption_brand is null and f.organization_id is null and f.dmd_revenue is null
                 and equal_null(f.transaction_date_id, iff(f.used_date_id <= 20230803, f.used_date_id, null))) as no_txn_rows
    from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
    group by f.code
),
j as (
    select b.*, p.code_lc
    from by_code as b
    left join pre_cutover_codes as p on p.code_lc = lower(b.code)
)
select 'NO_TXN_BRANCH_OVERLAP' as key, count_if(no_txn_rows > 0 and txn_rows > 0 and code_lc is null) as ttl_cust, 0 as dmd
from j
union all
select 'PRE_POST_CUTOVER_OVERLAP', count_if(code_lc is not null and post_cutover_rows > 0), 0
from j$$),

-- --------------------------------------------------------------------------
-- [7] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs exact duplicate rows (the model grain is one row
--            per distinct combination of all columns, from the UNION)
-- Key      : 'DUPLICATE_ROWS'
-- TTL_CUST : exact duplicate rows
-- DMD      : rows with a NULL coupon code
-- Fails if : more than 5 duplicate or code-less rows
-- Why      : duplicates inflate coupon counts and revenue
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'DUPLICATE GRAIN', 'INTEGRITY',
 'The fact must contain no exact duplicate rows (TTL_CUST) and no rows with a NULL coupon code (DMD). Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('DUPLICATE_ROWS')$$,
$$select 'DUPLICATE_ROWS' as key,
    count(*) - (select count(*) from (select distinct * from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW)) as ttl_cust,
    count_if(code is null) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW$$),

-- --------------------------------------------------------------------------
-- [8] ORPHAN ORGANIZATION                                        (INTEGRITY)
-- Compares : expected 0 vs fact rows whose ORGANIZATION_ID is not in
--            DIM_ORGANIZATION_SUMMARY.ID
-- Key      : 'ORPHAN_ORGANIZATION_ID'
-- TTL_CUST : orphan rows
-- DMD      : distinct orphan organization ids
-- Rules    : NULL organization is valid (branch 3 and rows with no demand)
-- Fails if : more than 5 orphan rows
-- Why      : store-level coupon reports join to this dimension
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'ORPHAN ORGANIZATION', 'INTEGRITY',
 'Every non-NULL ORGANIZATION_ID must exist in DIM_ORGANIZATION_SUMMARY.ID (NULL is valid for transaction-less rows). TTL_CUST = orphan rows, DMD = distinct orphan ids. Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('ORPHAN_ORGANIZATION_ID')$$,
$$select 'ORPHAN_ORGANIZATION_ID' as key, count(*) as ttl_cust, count(distinct f.organization_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW as f
left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as o on o.id = f.organization_id
where f.organization_id is not null and o.id is null$$),

-- --------------------------------------------------------------------------
-- [9] DOMAIN AND DAYS TO USAGE                                   (INTEGRITY)
-- Compares : expected 0 vs rows breaking a value rule
-- Keys     : DISTRIBUTION_CHANNEL   - Direct / Retail (DMD = NULL channel on
--                                     rows that have a transaction)
--            EMPLOYEE_FLAG          - 0 or 1
--            STATUS                 - used / redeemed / expired / invalid /
--                                     reissued / deleted (DMD = NULL status on
--                                     a matched coupon)
--            STATUS_TYPE            - 1, 2 or 3
--            LOYALTY_TIER           - Insider / Star / Icon / Icon+ /
--                                     Non-Loyalty
--            BRAND                  - 'Madewell' with brand_sort 3
--            NEGATIVE_DAYS_TO_USAGE - days_to_usage >= 0 (DMD = codes)
-- TTL_CUST : violating rows for that rule
-- Fails if : more than 5 violating rows for any rule
-- Why      : unexpected values fall out of report filters
-- --------------------------------------------------------------------------
('fct_coupon_usage__mw', 'MW', 'DOMAIN AND DAYS TO USAGE', 'INTEGRITY',
 'Value rules: distribution channel Direct / Retail, employee flag 0 / 1, valid coupon status, status type 1-3, MW tier or Non-Loyalty, brand Madewell with brand_sort 3, days_to_usage >= 0. TTL_CUST = violating rows per rule.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd
from values ('DISTRIBUTION_CHANNEL'), ('EMPLOYEE_FLAG'), ('STATUS'), ('STATUS_TYPE'), ('LOYALTY_TIER'), ('BRAND'), ('NEGATIVE_DAYS_TO_USAGE')$$,
$$with f as (
    select * from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__MW
)
select 'DISTRIBUTION_CHANNEL' as key,
    count_if(distribution_channel not in ('Direct', 'Retail')) as ttl_cust,
    count_if(distribution_channel is null and transaction_id is not null) as dmd
from f
union all
select 'EMPLOYEE_FLAG', count_if(employee_flag is null or employee_flag not in (0, 1)), 0 from f
union all
select 'STATUS',
    count_if(status not in ('used', 'redeemed', 'expired', 'invalid', 'reissued', 'deleted')),
    count_if(status is null and loyalty_coupon_id is not null)
from f
union all
select 'STATUS_TYPE', count_if(status_type not in (1, 2, 3)), 0 from f
union all
select 'LOYALTY_TIER', count_if(loyalty_tier is null or loyalty_tier not in ('Insider', 'Star', 'Icon', 'Icon+', 'Non-Loyalty')), 0 from f
union all
select 'BRAND', count_if(brand is distinct from 'Madewell' or brand_sort is distinct from 3), 0 from f
union all
select 'NEGATIVE_DAYS_TO_USAGE', count_if(days_to_usage < 0), count(distinct iff(days_to_usage < 0, code, null)) from f$$);
