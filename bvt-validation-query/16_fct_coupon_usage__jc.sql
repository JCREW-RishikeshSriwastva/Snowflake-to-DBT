/*
================================================================================
 BVT - J.Crew / Factory | File 16: fct_coupon_usage__jc (10 checks)
--------------------------------------------------------------------------------
 The fact (Passport coupon stats and usage) is a UNION of three populations:
   branch 1 - coupons used after the cut-over (loyalty purchase events)
   branch 2 - coupons used before the cut-over (STG_LOYALTY_JC__TRANS_REWARDS,
              brand <> 'MW', orderdate <= legacy_loyalty_reward_cutoff =
              '20230803'), codes not already in branch 1
   branch 3 - coupons in neither branch (no transaction)
 so every distinct coupon code reaches the fact exactly once by branch.
 JC vs MW: demand window is coupon_demand_start_fiscal_year = 2022 (calendar
 fiscal year of the transaction date), demand is matched on order id only
 (left joins), status type comes from C_STATUSTYPEBRAND, tiers are Green /
 Navy / Gold, BRAND is the constant 'JCFA' (brand_sort 3) and the J.Crew vs
 Factory split is REDEMPTION_BRAND (store C_BRAND). Code prefixes 6858 / 6848
 only drive the default REWARD_NAME ('fa-rtl-acquisition' / '20-FP-FACTORY').
 Extra JC columns: MCID (JCCC identity -> master), JCCC_TENDER,
 JCCC_CARDHOLDER, JCCC_CUSTOMERS_CARDHOLDERS_FILTER.
 Window: rolling_start_date_id (start of FY-2) through yesterday for the
 coupon counts; last 3 complete calendar months for demand.
 Access: DIM_ORGANIZATION_SUMMARY and DBT_STG_JCCC.STG_JCCC__IDENTITIES must
 be granted to the role that runs the BVT.
 Integrity checks: staging returns 0, processed returns violations x 10.
================================================================================
*/

insert into EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY
    (table_name, brand, query_type, check_category, check_description, staging_query, processed_query)
values

-- --------------------------------------------------------------------------
-- [1] ISSUED BY MONTH                                       (RECONCILIATION)
-- Compares : coupons issued per month in loyalty staging (STG_LOYALTY_JC__
--            COUPONS) vs FCT_COUPON_USAGE__JC
-- Key      : issue month YYYYMM (from REDEEMED_AT = the model ISSUE_DATE_ID)
-- TTL_CUST : distinct coupon codes
-- DMD      : distinct loyalty coupon ids
-- Filters  : issued on or after the rolling-window start and before today
-- Fails if : any month differs by more than 5
-- Why      : proves every issued coupon reaches the fact
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'ISSUED BY MONTH', 'RECONCILIATION',
 'Coupons issued per issue month (REDEEMED_AT, the model ISSUE_DATE_ID) in the rolling window up to yesterday: distinct codes (TTL_CUST) and distinct loyalty coupon ids (DMD), staging vs fact.',
$$with coupons as (
    select distinct code, status, loyalty_coupon_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__COUPONS
)
select left(c.redeemed_date_id, 6)::varchar as key, count(distinct c.code) as ttl_cust, count(distinct c.loyalty_coupon_id) as dmd
from coupons as c
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.redeemed_date_id >= w.rolling_start_date_id and c.redeemed_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$,
$$select left(f.issue_date_id, 6)::varchar as key, count(distinct f.code) as ttl_cust, count(distinct f.loyalty_coupon_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where f.issue_date_id >= w.rolling_start_date_id and f.issue_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [2] ISSUED BY STATUS                                      (RECONCILIATION)
-- Compares : same coupon population as [1], grouped by coupon status
-- Key      : coupon status (e.g. 'used' / 'redeemed' / 'expired' / '(NULL)')
-- TTL_CUST : distinct coupon codes
-- DMD      : distinct loyalty coupon ids
-- Filters  : same as [1]
-- Fails if : any status differs by more than 5
-- Why      : proves coupon status is carried correctly
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'ISSUED BY STATUS', 'RECONCILIATION',
 'Same population as ISSUED BY MONTH grouped by coupon status: distinct codes (TTL_CUST) and distinct loyalty coupon ids (DMD), staging vs fact.',
$$with coupons as (
    select distinct code, status, loyalty_coupon_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__COUPONS
)
select coalesce(c.status, '(NULL)')::varchar as key, count(distinct c.code) as ttl_cust, count(distinct c.loyalty_coupon_id) as dmd
from coupons as c
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.redeemed_date_id >= w.rolling_start_date_id and c.redeemed_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$,
$$select coalesce(f.status, '(NULL)')::varchar as key, count(distinct f.code) as ttl_cust, count(distinct f.loyalty_coupon_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where f.issue_date_id >= w.rolling_start_date_id and f.issue_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [3] USED BY MONTH                                         (RECONCILIATION)
-- Compares : coupons used per month (USED_AT) in staging vs the fact
-- Key      : used month YYYYMM
-- TTL_CUST : distinct coupon codes
-- DMD      : distinct loyalty coupon ids
-- Filters  : used on or after the rolling-window start and before today
--            (JC left-joins the issue calendar, so no issue-date filter)
-- Fails if : any month differs by more than 5
-- Why      : coupon redemption reports are built on the used month
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'USED BY MONTH', 'RECONCILIATION',
 'Coupons used per month of USED_AT in the rolling window up to yesterday: distinct codes (TTL_CUST) and distinct loyalty coupon ids (DMD), staging vs fact.',
$$with coupons as (
    select distinct code, status, loyalty_coupon_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__COUPONS
)
select left(c.used_date_id, 6)::varchar as key, count(distinct c.code) as ttl_cust, count(distinct c.loyalty_coupon_id) as dmd
from coupons as c
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where c.used_date_id >= w.rolling_start_date_id and c.used_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$,
$$select left(f.used_date_id, 6)::varchar as key, count(distinct f.code) as ttl_cust, count(distinct f.loyalty_coupon_id) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
cross join EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__FISCAL_WINDOWS as w
where f.used_date_id >= w.rolling_start_date_id and f.used_date_id < to_number(to_char(current_date(), 'YYYYMMDD'))
group by 1$$),

-- --------------------------------------------------------------------------
-- [4] DEMAND BY TRANSACTION MONTH                           (RECONCILIATION)
-- Compares : coupon demand recomputed from loyalty events + coupons + CDP JC
--            transactions (branch 1) vs DMD_UNITS / DMD_REVENUE in the fact,
--            for the last 3 complete calendar months
-- Key      : transaction month YYYYMM (CDP transaction date, the model
--            TRANSACTION_DATE_ID)
-- TTL_CUST : units bought with the coupon (rounded sum of quantity)
-- DMD      : demand revenue (rounded sum of sale revenue)
-- Filters  : branch 1 only (purchase events with an order id; reward codes
--            and offer / POS codes paired by position, UNION ALL as in the
--            model); Shipped / Demand JC transactions whose transaction date
--            is in fiscal year >= 2022 (coupon_demand_start_fiscal_year),
--            matched on order id only; coupon, JCCC identity map and weekly
--            snapshot left-joined; rows grouped and de-duplicated on the
--            model's output columns (fan-out kept, as in the model)
-- Fails if : any month differs by more than 5 units or 5 revenue
-- Why      : the coupon revenue KPI of the Passport Reward Analysis report
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'DEMAND BY TRANSACTION MONTH', 'RECONCILIATION',
 'Branch-1 coupon demand for the last 3 complete calendar months, recomputed from JC loyalty purchase events, coupons and Shipped / Demand CDP JC transactions (fiscal year >= 2022, matched on order id) with the model grouping. TTL_CUST = units, DMD = revenue.',
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
),
cal as (
    select id, date, fiscal_year, fiscal_week from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
),
demand as (
    select distinct
        ts.transactionid, ts.mastercustomerid, ts.c_loyaltyflag, ts.c_loyaltytier,
        t.id as transaction_date_id, o.type as channel, o.c_brand, oo.id as organization_id,
        case when c.c_employeeflag = 'Y' and c.c_employeeenddate is not null then 1 else 0 end as employee_flag,
        ts.c_statustypebrand,
        sum(ts.salerevenue) as salerevenue, sum(ts.quantity) as quantity, sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards, ts.c_plccflag as jccc_tender, ts.c_cobrandflag as cobrand_flag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY as ts
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY as c on c.mastercustomerid = ts.mastercustomerid
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY as o on o.id = ts.organizationid
    left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as oo on oo.organizationid = ts.organizationid
    inner join cal as t on t.date = date(ts.transactiondate)
    cross join bounds as b
    where ts.subtype in ('Shipped', 'Demand') and t.fiscal_year >= 2022 and t.id between b.start_id and b.end_id
    group by all
),
events as (
    select e.*
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__EVENTS as e
    where e.order_id is not null and e.type = 'purchase'
      and e.order_id in (select transactionid from demand)
),
reward_events as (
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, trim(t.value) as reward_code,
        'transactional_reward1' as pos_code, e.tier_at_event
    from events as e, lateral split_to_table(e.reward_code, ',') as t
    where e.reward_code is not null
    union all
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, trim(t.value), trim(l.value), e.tier_at_event
    from events as e, lateral split_to_table(e.offers_redeemed, ',') as t, lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index and trim(t.value) is not null
),
coupons as (
    select distinct * from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__COUPONS
),
customers as (
    select distinct cs.mastercustomerid, cs.c_plccpartnerid, cs.c_cobrandpartnerid, c.c_loyaltyid as loyaltyid, cs.c_plccflag, cs.c_cobrandflag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY as cs
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__MASTERCUSTOMER as mc on mc.mastercustomerid = cs.mastercustomerid
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMER as c on c.id = mc.customerid
    where c.c_loyaltyid is not null
),
map_cust as (
    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from EDW_MARKETING.DBT_STG_JCCC.STG_JCCC__IDENTITIES as i
    inner join customers as c on c.c_plccpartnerid = i.identity_value and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'plcc'
    union
    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from EDW_MARKETING.DBT_STG_JCCC.STG_JCCC__IDENTITIES as i
    inner join customers as c on c.c_cobrandpartnerid = i.identity_value and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'cob'
),
snapshot as (
    select distinct external_customer_id, top_tier_name, fiscalyear, fiscalweek
    from EDW_MARKETING.DBT_INT_MARKETING.INT_LOYALTY_SNAPSHOTS_JC__FILTERED_TO_WEEK_END
),
branch1 as (
    select distinct * from (
        select
            cu.mastercustomerid as mcid, rd.id as issue_date_id, ts.c_brand as redemption_brand,
            coalesce(csu.top_tier_name,
                case lower(r.tier_at_event) when 'green' then 'Green' when 'navy' then 'Navy' when 'gold' then 'Gold' end,
                'Non-Loyalty') as loyalty_tier,
            coalesce(c.code, r.order_id) as code,
            coalesce(c.pos_code, r.pos_code,
                case when c.code like '6858%' then 'fa-rtl-acquisition' when c.code like '6848%' then '20-FP-FACTORY' end) as reward_name,
            c.status, c.loyalty_coupon_id, ed.id as expiration_date_id, ud.id as used_date_id,
            ts.transaction_date_id, ts.organization_id, ts.employee_flag,
            datediff(day, date(c.redeemed_at), date(c.used_at)) as days_to_usage,
            case ts.channel when 'Digital' then 'Direct' when 'Physical' then 'Retail' end as distribution_channel,
            case ts.c_statustypebrand when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
            sum(iff(r.reward_code is not null, ts.salerevenue, null)) as dmd_revenue,
            sum(iff(r.reward_code is not null, ts.quantity, null)) as dmd_units,
            r.order_id as transaction_id,
            iff(try_to_number(ts.jccc_tender) in (1, 3) or try_to_number(ts.cobrand_flag) = 1, 'Yes', 'No') as jccc_tender,
            iff(cu.c_plccflag = 'Y' or cu.c_cobrandflag = 'Y', 'Yes', 'No') as jccc_cardholder
        from reward_events as r
        left join coupons as c
            on c.loyalty_customer_id = r.loyalty_customer_id and c.external_customer_id = r.external_customer_id and c.code = r.reward_code
        left join map_cust as cu on cu.external_customer_id = c.external_customer_id
        inner join demand as ts on ts.transactionid = r.order_id
        left join cal as rd on rd.date = date(c.redeemed_at)
        left join snapshot as csu
            on csu.external_customer_id = c.external_customer_id and csu.fiscalyear = rd.fiscal_year and csu.fiscalweek = rd.fiscal_week
        left join cal as ed on ed.date = date(c.expires_at)
        left join cal as ud on ud.date = date(c.used_at)
        group by all
    )
)
select left(f.transaction_date_id, 6)::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from branch1 as f
group by 1$$,
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
)
select left(f.transaction_date_id, 6)::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
cross join bounds as b
where f.transaction_date_id between b.start_id and b.end_id and f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [5] DEMAND BY CHANNEL AND STATUS TYPE                     (RECONCILIATION)
-- Compares : the same demand recompute as [4], split by channel and customer
--            brand status (C_STATUSTYPEBRAND)
-- Key      : channel | status type, e.g. 'Direct|2'
--            (Digital store -> Direct, Physical -> Retail;
--             New 1, Continuing 2, Reactivated 3)
-- TTL_CUST : units
-- DMD      : demand revenue
-- Filters  : same as [4]
-- Fails if : any key differs by more than 5
-- Why      : proves the channel and status mapping of coupon demand
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'DEMAND BY CHANNEL AND STATUS TYPE', 'RECONCILIATION',
 'Same recompute as DEMAND BY TRANSACTION MONTH keyed by distribution channel (Digital -> Direct, Physical -> Retail) and status type from C_STATUSTYPEBRAND (New 1, Continuing 2, Reactivated 3). TTL_CUST = units, DMD = revenue.',
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
),
cal as (
    select id, date, fiscal_year, fiscal_week from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
),
demand as (
    select distinct
        ts.transactionid, ts.mastercustomerid, ts.c_loyaltyflag, ts.c_loyaltytier,
        t.id as transaction_date_id, o.type as channel, o.c_brand, oo.id as organization_id,
        case when c.c_employeeflag = 'Y' and c.c_employeeenddate is not null then 1 else 0 end as employee_flag,
        ts.c_statustypebrand,
        sum(ts.salerevenue) as salerevenue, sum(ts.quantity) as quantity, sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards, ts.c_plccflag as jccc_tender, ts.c_cobrandflag as cobrand_flag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY as ts
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY as c on c.mastercustomerid = ts.mastercustomerid
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY as o on o.id = ts.organizationid
    left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as oo on oo.organizationid = ts.organizationid
    inner join cal as t on t.date = date(ts.transactiondate)
    cross join bounds as b
    where ts.subtype in ('Shipped', 'Demand') and t.fiscal_year >= 2022 and t.id between b.start_id and b.end_id
    group by all
),
events as (
    select e.*
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__EVENTS as e
    where e.order_id is not null and e.type = 'purchase'
      and e.order_id in (select transactionid from demand)
),
reward_events as (
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, trim(t.value) as reward_code,
        'transactional_reward1' as pos_code, e.tier_at_event
    from events as e, lateral split_to_table(e.reward_code, ',') as t
    where e.reward_code is not null
    union all
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, trim(t.value), trim(l.value), e.tier_at_event
    from events as e, lateral split_to_table(e.offers_redeemed, ',') as t, lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index and trim(t.value) is not null
),
coupons as (
    select distinct * from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__COUPONS
),
customers as (
    select distinct cs.mastercustomerid, cs.c_plccpartnerid, cs.c_cobrandpartnerid, c.c_loyaltyid as loyaltyid, cs.c_plccflag, cs.c_cobrandflag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY as cs
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__MASTERCUSTOMER as mc on mc.mastercustomerid = cs.mastercustomerid
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMER as c on c.id = mc.customerid
    where c.c_loyaltyid is not null
),
map_cust as (
    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from EDW_MARKETING.DBT_STG_JCCC.STG_JCCC__IDENTITIES as i
    inner join customers as c on c.c_plccpartnerid = i.identity_value and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'plcc'
    union
    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from EDW_MARKETING.DBT_STG_JCCC.STG_JCCC__IDENTITIES as i
    inner join customers as c on c.c_cobrandpartnerid = i.identity_value and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'cob'
),
snapshot as (
    select distinct external_customer_id, top_tier_name, fiscalyear, fiscalweek
    from EDW_MARKETING.DBT_INT_MARKETING.INT_LOYALTY_SNAPSHOTS_JC__FILTERED_TO_WEEK_END
),
branch1 as (
    select distinct * from (
        select
            cu.mastercustomerid as mcid, rd.id as issue_date_id, ts.c_brand as redemption_brand,
            coalesce(csu.top_tier_name,
                case lower(r.tier_at_event) when 'green' then 'Green' when 'navy' then 'Navy' when 'gold' then 'Gold' end,
                'Non-Loyalty') as loyalty_tier,
            coalesce(c.code, r.order_id) as code,
            coalesce(c.pos_code, r.pos_code,
                case when c.code like '6858%' then 'fa-rtl-acquisition' when c.code like '6848%' then '20-FP-FACTORY' end) as reward_name,
            c.status, c.loyalty_coupon_id, ed.id as expiration_date_id, ud.id as used_date_id,
            ts.transaction_date_id, ts.organization_id, ts.employee_flag,
            datediff(day, date(c.redeemed_at), date(c.used_at)) as days_to_usage,
            case ts.channel when 'Digital' then 'Direct' when 'Physical' then 'Retail' end as distribution_channel,
            case ts.c_statustypebrand when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
            sum(iff(r.reward_code is not null, ts.salerevenue, null)) as dmd_revenue,
            sum(iff(r.reward_code is not null, ts.quantity, null)) as dmd_units,
            r.order_id as transaction_id,
            iff(try_to_number(ts.jccc_tender) in (1, 3) or try_to_number(ts.cobrand_flag) = 1, 'Yes', 'No') as jccc_tender,
            iff(cu.c_plccflag = 'Y' or cu.c_cobrandflag = 'Y', 'Yes', 'No') as jccc_cardholder
        from reward_events as r
        left join coupons as c
            on c.loyalty_customer_id = r.loyalty_customer_id and c.external_customer_id = r.external_customer_id and c.code = r.reward_code
        left join map_cust as cu on cu.external_customer_id = c.external_customer_id
        inner join demand as ts on ts.transactionid = r.order_id
        left join cal as rd on rd.date = date(c.redeemed_at)
        left join snapshot as csu
            on csu.external_customer_id = c.external_customer_id and csu.fiscalyear = rd.fiscal_year and csu.fiscalweek = rd.fiscal_week
        left join cal as ed on ed.date = date(c.expires_at)
        left join cal as ud on ud.date = date(c.used_at)
        group by all
    )
)
select (coalesce(f.distribution_channel, '(NULL)') || '|' || coalesce(to_varchar(f.status_type), '(NULL)'))::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from branch1 as f
group by 1$$,
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
)
select (coalesce(f.distribution_channel, '(NULL)') || '|' || coalesce(to_varchar(f.status_type), '(NULL)'))::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
cross join bounds as b
where f.transaction_date_id between b.start_id and b.end_id and f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [6] DEMAND BY BRAND                                       (RECONCILIATION)
-- Compares : the same demand recompute as [4], split J.Crew vs Factory by
--            REDEMPTION_BRAND (C_BRAND of the transaction store)
-- Key      : redemption brand as stored in CDP JC ORGANIZATIONSUMMARY.C_BRAND
--            ('(NULL)' when the store is unknown)
-- TTL_CUST : units
-- DMD      : demand revenue
-- Filters  : same as [4]
-- Fails if : any brand differs by more than 5
-- Why      : coupon demand is reported separately for J.Crew and Factory
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'DEMAND BY BRAND', 'RECONCILIATION',
 'Same recompute as DEMAND BY TRANSACTION MONTH keyed by REDEMPTION_BRAND (store C_BRAND, J.Crew vs Factory). BRAND itself is the constant JCFA, so the split uses the redemption store. TTL_CUST = units, DMD = revenue.',
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
),
cal as (
    select id, date, fiscal_year, fiscal_week from EDW_MARKETING.DBT_INT_MARKETING.INT_CALENDAR__ENRICHED
),
demand as (
    select distinct
        ts.transactionid, ts.mastercustomerid, ts.c_loyaltyflag, ts.c_loyaltytier,
        t.id as transaction_date_id, o.type as channel, o.c_brand, oo.id as organization_id,
        case when c.c_employeeflag = 'Y' and c.c_employeeenddate is not null then 1 else 0 end as employee_flag,
        ts.c_statustypebrand,
        sum(ts.salerevenue) as salerevenue, sum(ts.quantity) as quantity, sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards, ts.c_plccflag as jccc_tender, ts.c_cobrandflag as cobrand_flag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__TRANSACTIONSUMMARY as ts
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY as c on c.mastercustomerid = ts.mastercustomerid
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__ORGANIZATIONSUMMARY as o on o.id = ts.organizationid
    left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as oo on oo.organizationid = ts.organizationid
    inner join cal as t on t.date = date(ts.transactiondate)
    cross join bounds as b
    where ts.subtype in ('Shipped', 'Demand') and t.fiscal_year >= 2022 and t.id between b.start_id and b.end_id
    group by all
),
events as (
    select e.*
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__EVENTS as e
    where e.order_id is not null and e.type = 'purchase'
      and e.order_id in (select transactionid from demand)
),
reward_events as (
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, trim(t.value) as reward_code,
        'transactional_reward1' as pos_code, e.tier_at_event
    from events as e, lateral split_to_table(e.reward_code, ',') as t
    where e.reward_code is not null
    union all
    select distinct e.order_id, e.external_customer_id, e.loyalty_customer_id, trim(t.value), trim(l.value), e.tier_at_event
    from events as e, lateral split_to_table(e.offers_redeemed, ',') as t, lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index and trim(t.value) is not null
),
coupons as (
    select distinct * from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__COUPONS
),
customers as (
    select distinct cs.mastercustomerid, cs.c_plccpartnerid, cs.c_cobrandpartnerid, c.c_loyaltyid as loyaltyid, cs.c_plccflag, cs.c_cobrandflag
    from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMERSUMMARY as cs
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__MASTERCUSTOMER as mc on mc.mastercustomerid = cs.mastercustomerid
    left join EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__CUSTOMER as c on c.id = mc.customerid
    where c.c_loyaltyid is not null
),
map_cust as (
    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from EDW_MARKETING.DBT_STG_JCCC.STG_JCCC__IDENTITIES as i
    inner join customers as c on c.c_plccpartnerid = i.identity_value and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'plcc'
    union
    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from EDW_MARKETING.DBT_STG_JCCC.STG_JCCC__IDENTITIES as i
    inner join customers as c on c.c_cobrandpartnerid = i.identity_value and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'cob'
),
snapshot as (
    select distinct external_customer_id, top_tier_name, fiscalyear, fiscalweek
    from EDW_MARKETING.DBT_INT_MARKETING.INT_LOYALTY_SNAPSHOTS_JC__FILTERED_TO_WEEK_END
),
branch1 as (
    select distinct * from (
        select
            cu.mastercustomerid as mcid, rd.id as issue_date_id, ts.c_brand as redemption_brand,
            coalesce(csu.top_tier_name,
                case lower(r.tier_at_event) when 'green' then 'Green' when 'navy' then 'Navy' when 'gold' then 'Gold' end,
                'Non-Loyalty') as loyalty_tier,
            coalesce(c.code, r.order_id) as code,
            coalesce(c.pos_code, r.pos_code,
                case when c.code like '6858%' then 'fa-rtl-acquisition' when c.code like '6848%' then '20-FP-FACTORY' end) as reward_name,
            c.status, c.loyalty_coupon_id, ed.id as expiration_date_id, ud.id as used_date_id,
            ts.transaction_date_id, ts.organization_id, ts.employee_flag,
            datediff(day, date(c.redeemed_at), date(c.used_at)) as days_to_usage,
            case ts.channel when 'Digital' then 'Direct' when 'Physical' then 'Retail' end as distribution_channel,
            case ts.c_statustypebrand when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
            sum(iff(r.reward_code is not null, ts.salerevenue, null)) as dmd_revenue,
            sum(iff(r.reward_code is not null, ts.quantity, null)) as dmd_units,
            r.order_id as transaction_id,
            iff(try_to_number(ts.jccc_tender) in (1, 3) or try_to_number(ts.cobrand_flag) = 1, 'Yes', 'No') as jccc_tender,
            iff(cu.c_plccflag = 'Y' or cu.c_cobrandflag = 'Y', 'Yes', 'No') as jccc_cardholder
        from reward_events as r
        left join coupons as c
            on c.loyalty_customer_id = r.loyalty_customer_id and c.external_customer_id = r.external_customer_id and c.code = r.reward_code
        left join map_cust as cu on cu.external_customer_id = c.external_customer_id
        inner join demand as ts on ts.transactionid = r.order_id
        left join cal as rd on rd.date = date(c.redeemed_at)
        left join snapshot as csu
            on csu.external_customer_id = c.external_customer_id and csu.fiscalyear = rd.fiscal_year and csu.fiscalweek = rd.fiscal_week
        left join cal as ed on ed.date = date(c.expires_at)
        left join cal as ud on ud.date = date(c.used_at)
        group by all
    )
)
select coalesce(f.redemption_brand, '(NULL)')::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from branch1 as f
group by 1$$,
$$with bounds as (
    select to_number(to_char(add_months(date_trunc('month', current_date()), -3), 'YYYYMMDD')) as start_id,
           to_number(to_char(date_trunc('month', current_date()) - 1, 'YYYYMMDD')) as end_id
)
select coalesce(f.redemption_brand, '(NULL)')::varchar as key, round(sum(f.dmd_units), 0) as ttl_cust, round(sum(f.dmd_revenue), 0) as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
cross join bounds as b
where f.transaction_date_id between b.start_id and b.end_id and f.transaction_id is not null
group by 1$$),

-- --------------------------------------------------------------------------
-- [7] BRANCH DISJOINT                                            (INTEGRITY)
-- Compares : expected 0 vs coupon codes that appear in more than one branch
-- Keys     : NO_TXN_BRANCH_OVERLAP    - codes with a branch-3 shaped row (no
--                                        transaction, store, brand, channel,
--                                        demand, JCCC tender 'No') AND a row
--                                        with a transaction (pre-cut-over
--                                        codes excluded)
--            PRE_POST_CUTOVER_OVERLAP - codes in the pre-cut-over rewards list
--                                        (brand <> 'MW', orderdate <=
--                                        '20230803') that also have a
--                                        post-cut-over row (transaction date
--                                        > 20230803)
-- TTL_CUST : overlapping codes x 10
-- DMD      : not used (0)
-- Filters  : none (full table)
-- Fails if : a single overlapping code for either key
-- Why      : the model excludes branch-1 codes from branch 2 and both from
--            branch 3 (NOT IN); an overlap double-counts coupons
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'BRANCH DISJOINT', 'INTEGRITY',
 'The three coupon populations must not share codes. NO_TXN_BRANCH_OVERLAP: codes with a transaction-less row and a transaction row. PRE_POST_CUTOVER_OVERLAP: pre-cut-over reward codes (orderdate <= 20230803) that also have a post-cut-over row. TTL_CUST = codes x 10.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('NO_TXN_BRANCH_OVERLAP'), ('PRE_POST_CUTOVER_OVERLAP')$$,
$$with pre_cutover_codes as (
    select distinct lower(rewards) as code_lc
    from EDW_MARKETING.DBT_STG_LOYALTY_JC.STG_LOYALTY_JC__TRANS_REWARDS
    where brand <> 'MW' and orderdate <= '20230803'
),
by_code as (
    select
        f.code,
        count_if(f.transaction_id is not null) as txn_rows,
        count_if(f.transaction_date_id > 20230803) as post_cutover_rows,
        count_if(f.transaction_id is null and f.transaction_date_id is null and f.redemption_brand is null and f.organization_id is null
                 and f.distribution_channel is null and f.dmd_revenue is null and f.jccc_tender = 'No') as no_txn_rows
    from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
    group by f.code
),
j as (
    select b.*, p.code_lc
    from by_code as b
    left join pre_cutover_codes as p on p.code_lc = lower(b.code)
)
select 'NO_TXN_BRANCH_OVERLAP' as key, count_if(no_txn_rows > 0 and txn_rows > 0 and code_lc is null) * 10 as ttl_cust, 0 as dmd
from j
union all
select 'PRE_POST_CUTOVER_OVERLAP', count_if(code_lc is not null and post_cutover_rows > 0) * 10, 0
from j$$),

-- --------------------------------------------------------------------------
-- [8] DUPLICATE GRAIN                                            (INTEGRITY)
-- Compares : expected 0 vs exact duplicate rows (the model grain is one row
--            per distinct combination of all columns, from the UNION)
-- Key      : 'DUPLICATE_ROWS'
-- TTL_CUST : exact duplicate rows x 10
-- DMD      : rows with a NULL coupon code x 10
-- Filters  : none (full table)
-- Fails if : a single duplicate or code-less row
-- Why      : duplicates inflate coupon counts and revenue
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'DUPLICATE GRAIN', 'INTEGRITY',
 'The fact must contain no exact duplicate rows (TTL_CUST x 10) and no rows with a NULL coupon code (DMD x 10). Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('DUPLICATE_ROWS')$$,
$$select 'DUPLICATE_ROWS' as key,
    (count(*) - (select count(*) from (select distinct * from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC))) * 10 as ttl_cust,
    count_if(code is null) * 10 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC$$),

-- --------------------------------------------------------------------------
-- [9] ORPHAN ORGANIZATION                                        (INTEGRITY)
-- Compares : expected 0 vs fact rows whose ORGANIZATION_ID is not in
--            DIM_ORGANIZATION_SUMMARY.ID
-- Key      : 'ORPHAN_ORGANIZATION_ID'
-- TTL_CUST : orphan rows x 10
-- DMD      : distinct orphan organization ids x 10
-- Filters  : NULL organization is valid (branch 3 and rows with no demand)
-- Fails if : a single orphan row
-- Why      : store-level coupon reports join to this dimension
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'ORPHAN ORGANIZATION', 'INTEGRITY',
 'Every non-NULL ORGANIZATION_ID must exist in DIM_ORGANIZATION_SUMMARY.ID (NULL is valid for transaction-less rows). TTL_CUST = orphan rows x 10, DMD = distinct orphan ids x 10. Expected 0.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd from values ('ORPHAN_ORGANIZATION_ID')$$,
$$select 'ORPHAN_ORGANIZATION_ID' as key, count(*) * 10 as ttl_cust, count(distinct f.organization_id) * 10 as dmd
from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC as f
left join EDW_MARKETING.DBT_MARKETING.DIM_ORGANIZATION_SUMMARY as o on o.id = f.organization_id
where f.organization_id is not null and o.id is null$$),

-- --------------------------------------------------------------------------
-- [10] DOMAIN AND DAYS TO USAGE                                  (INTEGRITY)
-- Compares : expected 0 vs rows breaking a value rule
-- Keys     : DISTRIBUTION_CHANNEL   - Direct / Retail (DMD = NULL channel on
--                                     rows that have a transaction date)
--            EMPLOYEE_FLAG          - 0 or 1
--            STATUS                 - used / redeemed / expired / invalid /
--                                     reissued / deleted (DMD = NULL status
--                                     on rows with a loyalty coupon id)
--            STATUS_TYPE            - 1, 2 or 3 when not NULL
--            LOYALTY_TIER           - Green / Navy / Gold / Non-Loyalty
--            BRAND                  - 'JCFA' with brand_sort 3
--            MCID                   - non-NULL MCID exists in CDP JC
--                                     MASTERCUSTOMER (DMD = distinct bad ids)
--            JCCC_TENDER            - 'Yes' / 'No', and 'No' when the row has
--                                     no transaction date
--            JCCC_CARDHOLDER        - 'Yes' / 'No', and 'No' when MCID is NULL
--            JCCC_FILTER            - 'Yes' exactly when tender and
--                                     cardholder are both 'Yes'
--            NEGATIVE_DAYS_TO_USAGE - days_to_usage >= 0 (DMD = codes)
-- TTL_CUST : violating rows x 10
-- DMD      : see keys, x 10
-- Filters  : none (full table)
-- Fails if : a single violating row for any rule
-- Why      : unexpected values fall out of report filters (the JCCC filter
--            drives the cardholder views of the coupon report)
-- --------------------------------------------------------------------------
('fct_coupon_usage__jc', 'JC', 'DOMAIN AND DAYS TO USAGE', 'INTEGRITY',
 'Value rules: distribution channel Direct / Retail, employee flag 0 / 1, valid coupon status, status type 1-3, JC tier or Non-Loyalty, brand JCFA with brand_sort 3, MCID exists in CDP JC master customer, JCCC tender / cardholder Yes / No and consistent, JCCC_CUSTOMERS_CARDHOLDERS_FILTER = Yes only when both are Yes, days_to_usage >= 0. TTL_CUST = violating rows x 10.',
$$select column1::varchar as key, 0 as ttl_cust, 0 as dmd
from values ('DISTRIBUTION_CHANNEL'), ('EMPLOYEE_FLAG'), ('STATUS'), ('STATUS_TYPE'), ('LOYALTY_TIER'), ('BRAND'), ('MCID'), ('JCCC_TENDER'), ('JCCC_CARDHOLDER'), ('JCCC_FILTER'), ('NEGATIVE_DAYS_TO_USAGE')$$,
$$with f as (
    select * from EDW_MARKETING.DBT_MARKETING.FCT_COUPON_USAGE__JC
)
select 'DISTRIBUTION_CHANNEL' as key,
    count_if(distribution_channel not in ('Direct', 'Retail')) * 10 as ttl_cust,
    count_if(distribution_channel is null and transaction_date_id is not null) * 10 as dmd
from f
union all
select 'EMPLOYEE_FLAG', count_if(employee_flag is null or employee_flag not in (0, 1)) * 10, 0 from f
union all
select 'STATUS',
    count_if(status not in ('used', 'redeemed', 'expired', 'invalid', 'reissued', 'deleted')) * 10,
    count_if(status is null and loyalty_coupon_id is not null) * 10
from f
union all
select 'STATUS_TYPE', count_if(status_type not in (1, 2, 3)) * 10, 0 from f
union all
select 'LOYALTY_TIER', count_if(loyalty_tier is null or loyalty_tier not in ('Green', 'Navy', 'Gold', 'Non-Loyalty')) * 10, 0 from f
union all
select 'BRAND', count_if(brand is distinct from 'JCFA' or brand_sort is distinct from 3) * 10, 0 from f
union all
select 'MCID', count_if(f.mcid is not null and m.mastercustomerid is null) * 10, count(distinct iff(f.mcid is not null and m.mastercustomerid is null, f.mcid, null)) * 10
from f
left join (select distinct mastercustomerid from EDW_MARKETING.DBT_STG_CDP_JC.STG_CDP_JC__MASTERCUSTOMER) as m on m.mastercustomerid = f.mcid
union all
select 'JCCC_TENDER', count_if(jccc_tender is null or jccc_tender not in ('Yes', 'No') or (transaction_date_id is null and jccc_tender <> 'No')) * 10, 0 from f
union all
select 'JCCC_CARDHOLDER', count_if(jccc_cardholder is null or jccc_cardholder not in ('Yes', 'No') or (mcid is null and jccc_cardholder <> 'No')) * 10, 0 from f
union all
select 'JCCC_FILTER', count_if(jccc_customers_cardholders_filter is distinct from iff(jccc_tender = 'Yes' and jccc_cardholder = 'Yes', 'Yes', 'No')) * 10, 0 from f
union all
select 'NEGATIVE_DAYS_TO_USAGE', count_if(days_to_usage < 0) * 10, count(distinct iff(days_to_usage < 0, code, null)) * 10 from f$$);
