-- J.Crew Passport coupon lifecycle and attributed demand (replaces USP_POPULATE_PASSPORT_COUPON_STATS_AND_USAGE ->
-- RPT."PASSPORT COUPON STATS AND USAGE"). Union of coupons used on the new loyalty platform (purchase events),
-- coupons used before var('legacy_loyalty_reward_cutoff') (T_LOY_TRANS_REWARDS) and coupons without a transaction.
-- Grain: one row per coupon code x transaction_id (transaction_id NULL for coupons without a transaction).
with customers as (

    select distinct
        cs.mastercustomerid,
        cs.c_plccpartnerid,
        cs.c_cobrandpartnerid,
        c.c_loyaltyid as loyaltyid,
        cs.c_plccflag,
        cs.c_cobrandflag
    from {{ ref('stg_cdp_jc__customersummary') }} as cs
    left join {{ ref('stg_cdp_jc__mastercustomer') }} as mc
        on mc.mastercustomerid = cs.mastercustomerid
    left join {{ ref('stg_cdp_jc__customer') }} as c
        on c.id = mc.customerid
    where c.c_loyaltyid is not null

),

identities as (

    select * from {{ ref('stg_jccc__identities') }}

),

-- J.Crew credit card (PLCC / co-brand) identities mapped to CDP_JC master customers
-- (CTE MAP_CUST in PASSPORT COUPON STATS AND USAGE.sql). Grain: mastercustomerid x loyalty id.
jccc_identities as (

    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from identities as i
    inner join customers as c
        on c.c_plccpartnerid = i.identity_value
       and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'plcc'

    union

    select distinct c.mastercustomerid, i.external_customer_id, c.c_plccflag, c.c_cobrandflag
    from identities as i
    inner join customers as c
        on c.c_cobrandpartnerid = i.identity_value
       and c.loyaltyid = i.external_customer_id
    where i.identity_type = 'cob'

),

coupons as (

    select distinct * from {{ ref('stg_loyalty_jc__coupons') }}

),

events as (

    select * from {{ ref('stg_loyalty_jc__events') }}
    where order_id is not null
      and type = 'purchase'

),

reward_codes as (

    select distinct
        e.order_id,
        e.external_customer_id,
        e.loyalty_customer_id,
        e.transaction_date,
        trim(t.value) as reward_code,
        'transactional_reward1' as pos_code,
        e.tier_at_event
    from events as e,
        lateral split_to_table(e.reward_code, ',') as t
    where e.reward_code is not null

),

offer_codes as (

    -- Offer codes and POS codes are paired by list position (D39).
    select distinct
        e.order_id,
        e.external_customer_id,
        e.loyalty_customer_id,
        e.transaction_date,
        trim(t.value) as reward_code,
        trim(l.value) as pos_code,
        e.tier_at_event
    from events as e,
        lateral split_to_table(e.offers_redeemed, ',') as t,
        lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index
      and trim(t.value) is not null

),

-- Purchase reward / offer codes per order (CTE ALL_REWARD in PASSPORT COUPON STATS AND USAGE.sql).
-- Grain: order_id x loyalty account x reward_code x pos_code.
reward_events as (

    select * from reward_codes
    union all
    select * from offer_codes

),

transactions as (

    select * from {{ ref('stg_cdp_jc__transactionsummary') }}
    where subtype in ('Shipped', 'Demand')

),

calendar as (

    select id, date, fiscal_year, fiscal_week from {{ ref('int_calendar__enriched') }}

),

-- Demand / shipped J.Crew + Factory transactions aggregated to order (CTE DMD_TRANS in PASSPORT COUPON STATS AND USAGE.sql).
-- Grain: one row per transactionid (plus the order-level attributes it is grouped by).
demand as (

    select
        ts.transactionid,
        ts.mastercustomerid,
        ts.c_loyaltyflag,
        ts.c_loyaltytier,
        t.id as transaction_date_id,
        o.type as channel,
        o.c_brand,
        o.id as organization_id,
        -- NOTE legacy difference: legacy flagged customers with c_employeeflag = 'Y' AND an employee end date
        -- (i.e. former employees). Employee status is now evaluated as of the transaction date (design D08),
        -- the same rule fct_transaction uses for "Employee Status at Transaction".
        iff(c.c_employeeflag = 'Y'
            and date(c.c_employeestartdate) <= t.date
            and (c.c_employeeenddate is null or date(c.c_employeeenddate) >= t.date), 1, 0) as employee_flag,
        ts.c_statustypebrand,
        -- D07: accept both 'Y' and numeric tender codes (legacy compared varchar flags to 1/3 and 1).
        (ts.c_plccflag = 'Y' or try_to_number(ts.c_plccflag) in (1, 3)) as is_plcc_tender,
        (ts.c_cobrandflag = 'Y' or try_to_number(ts.c_cobrandflag) = 1) as is_cobrand_tender,
        sum(ts.salerevenue) as salerevenue,
        sum(ts.quantity) as quantity,
        sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards
    from transactions as ts
    inner join calendar as t
        on t.date = date(ts.transactiondate)
    left join {{ ref('stg_cdp_jc__customersummary') }} as c
        on c.mastercustomerid = ts.mastercustomerid
    left join {{ ref('stg_cdp_jc__organizationsummary') }} as o
        on o.id = ts.organizationid
    where t.fiscal_year >= {{ var('coupon_demand_start_fiscal_year') }}
    group by all

),

cardholders as (

    -- NOTE legacy difference: legacy joined MAP_CUST directly and fanned out coupons whose loyalty id maps to several
    -- master customers / flag combinations; one row per loyalty id is kept (highest master id, any-card flag).
    select
        external_customer_id,
        max(mastercustomerid) as mastercustomerid,
        max(c_plccflag = 'Y' or c_cobrandflag = 'Y') as is_cardholder
    from jccc_identities
    group by external_customer_id

),

-- Replaces rpt.customer_jc_snapshot_tier (design D30).
tiers as (

    select loyalty_id, loyalty_tier, fiscalyear, fiscalweek
    from {{ ref('int_loyalty_tiers_jc__ranked_by_loyalty_id') }}

),

legacy_rewards as (

    -- NOTE legacy difference: legacy DISTINCT also included distr_chan and brand, repeating the join (inflated sums).
    select distinct rewards, transactionid, tier
    from {{ ref('stg_loyalty_jc__trans_rewards') }}
    where brand <> 'MW'
      and orderdate <= '{{ var('legacy_loyalty_reward_cutoff') }}'

),

used_after_cutover as (

    select
        cu.mastercustomerid as mcid,
        rd.id as issue_date_id,
        ts.c_brand as redemption_brand,
        coalesce(
            csu.loyalty_tier,
            case lower(r.tier_at_event) when 'green' then 'Green' when 'navy' then 'Navy' when 'gold' then 'Gold' end,
            'Non-Loyalty'
        ) as loyalty_tier,
        coalesce(c.code, r.order_id) as code,
        coalesce(c.pos_code, r.pos_code,
            case when c.code like '6858%' then 'fa-rtl-acquisition' when c.code like '6848%' then '20-FP-FACTORY' end
        ) as reward_name,
        c.status,
        c.loyalty_coupon_id,
        ed.id as expiration_date_id,
        ud.id as used_date_id,
        ts.transaction_date_id,
        ts.organization_id,
        ts.employee_flag,
        datediff(day, date(c.redeemed_at), date(c.used_at)) as days_to_usage,
        case ts.channel when 'Digital' then 'Direct' when 'Physical' then 'Retail' end as distribution_channel,
        case ts.c_statustypebrand when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
        sum(iff(r.reward_code is not null, ts.salerevenue, null)) as dmd_revenue,
        sum(iff(r.reward_code is not null, ts.quantity, null)) as dmd_units,
        sum(iff(r.reward_code is not null, ts.costbasis, null)) as dmd_cost_basis,
        sum(iff(r.reward_code is not null, ts.rewards, null)) as rewards_amount,
        r.order_id as transaction_id,
        -- D07: tender flags accept 'Y' and the numeric codes (legacy compared varchar flags to 1/3 and 1).
        iff(coalesce(ts.is_plcc_tender or ts.is_cobrand_tender, false), 'Yes', 'No') as jccc_tender,
        iff(coalesce(cu.is_cardholder, false), 'Yes', 'No') as jccc_cardholder
    from reward_events as r
    left join coupons as c
        on c.loyalty_customer_id = r.loyalty_customer_id
       and c.external_customer_id = r.external_customer_id
       and c.code = r.reward_code
    left join cardholders as cu
        on cu.external_customer_id = c.external_customer_id
    left join demand as ts
        on ts.transactionid = r.order_id
    left join calendar as rd
        on rd.date = date(c.redeemed_at)
    left join tiers as csu
        on csu.loyalty_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join calendar as ed
        on ed.date = date(c.expires_at)
    left join calendar as ud
        on ud.date = date(c.used_at)
    group by all

),

used_before_cutover as (

    select
        cu.mastercustomerid as mcid,
        rd.id as issue_date_id,
        ts.c_brand as redemption_brand,
        coalesce(
            r.tier,
            case
                when ts.c_loyaltytier like '%GREEN%' then 'Green'
                when ts.c_loyaltytier like '%NAVY%' then 'Navy'
                when ts.c_loyaltytier like '%GOLD%' then 'Gold'
                when ts.c_loyaltytier is null and cs.c_loyaltysignupdate is not null then 'Green'
            end,
            csu.loyalty_tier,
            'Non-Loyalty'
        ) as loyalty_tier,
        c.code,
        coalesce(c.pos_code,
            case when c.code like '6858%' then 'fa-rtl-acquisition' when c.code like '6848%' then '20-FP-FACTORY' end
        ) as reward_name,
        c.status,
        c.loyalty_coupon_id,
        ed.id as expiration_date_id,
        ud.id as used_date_id,
        ts.transaction_date_id,
        ts.organization_id,
        ts.employee_flag,
        datediff(day, date(c.redeemed_at), date(c.used_at)) as days_to_usage,
        case ts.channel when 'Digital' then 'Direct' when 'Physical' then 'Retail' end as distribution_channel,
        case ts.c_statustypebrand when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
        sum(iff(r.rewards is not null, ts.salerevenue, null)) as dmd_revenue,
        sum(iff(r.rewards is not null, ts.quantity, null)) as dmd_units,
        sum(iff(r.rewards is not null, ts.costbasis, null)) as dmd_cost_basis,
        sum(iff(r.rewards is not null, ts.rewards, null)) as rewards_amount,
        ts.transactionid as transaction_id,
        iff(coalesce(ts.is_plcc_tender or ts.is_cobrand_tender, false), 'Yes', 'No') as jccc_tender,
        iff(coalesce(cu.is_cardholder, false), 'Yes', 'No') as jccc_cardholder
    from coupons as c
    inner join legacy_rewards as r
        on lower(c.code) = lower(r.rewards)
    left join cardholders as cu
        on cu.external_customer_id = c.external_customer_id
    left join demand as ts
        on ts.transactionid = r.transactionid
    left join {{ ref('stg_cdp_jc__customersummary') }} as cs
        on cs.mastercustomerid = ts.mastercustomerid
    left join calendar as rd
        on rd.date = date(c.redeemed_at)
    left join tiers as csu
        on csu.loyalty_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join calendar as ed
        on ed.date = date(c.expires_at)
    left join calendar as ud
        on ud.date = date(c.used_at)
    -- D38: NOT EXISTS instead of CODE NOT IN (...), NULL-safe with the same result.
    where not exists (select 1 from used_after_cutover as a where a.code = c.code)
    group by all

),

without_transaction as (

    select distinct
        cu.mastercustomerid as mcid,
        rd.id as issue_date_id,
        null::varchar as redemption_brand,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier,
        c.code,
        coalesce(c.pos_code,
            case when c.code like '6858%' then 'fa-rtl-acquisition' when c.code like '6848%' then '20-FP-FACTORY' end
        ) as reward_name,
        c.status,
        c.loyalty_coupon_id,
        ed.id as expiration_date_id,
        ud.id as used_date_id,
        null::number as transaction_date_id,
        null::varchar as organization_id,
        0 as employee_flag,
        datediff(day, date(c.redeemed_at), date(c.used_at)) as days_to_usage,
        null::varchar as distribution_channel,
        null::number as status_type,
        null::float as dmd_revenue,
        null::number as dmd_units,
        null::float as dmd_cost_basis,
        null::float as rewards_amount,
        null::varchar as transaction_id,
        'No' as jccc_tender,
        iff(coalesce(cu.is_cardholder, false), 'Yes', 'No') as jccc_cardholder
    from coupons as c
    left join cardholders as cu
        on cu.external_customer_id = c.external_customer_id
    left join calendar as rd
        on rd.date = date(c.redeemed_at)
    left join tiers as csu
        on csu.loyalty_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join calendar as ed
        on ed.date = date(c.expires_at)
    left join calendar as ud
        on ud.date = date(c.used_at)
    where not exists (select 1 from used_after_cutover as a where a.code = c.code)
      and not exists (select 1 from used_before_cutover as b where b.code = c.code)

),

unioned as (

    select * from used_before_cutover
    union all
    select * from used_after_cutover
    union all
    select * from without_transaction

)

select
    {{ dbt_utils.generate_surrogate_key(['code', 'transaction_id']) }} as coupon_usage_key,
    mcid,
    issue_date_id,
    'JCFA' as brand,
    redemption_brand,
    loyalty_tier,
    3 as brand_sort,
    code,
    reward_name,
    status,
    loyalty_coupon_id,
    expiration_date_id,
    used_date_id,
    transaction_date_id,
    organization_id,
    coalesce(employee_flag, 0) as employee_flag,
    days_to_usage,
    distribution_channel,
    status_type,
    dmd_revenue,
    dmd_units,
    dmd_cost_basis,
    rewards_amount,
    transaction_id,
    jccc_tender,
    jccc_cardholder,
    iff(jccc_tender = 'Yes' and jccc_cardholder = 'Yes', 'Yes', 'No') as jccc_customers_cardholders_filter
from unioned
-- NOTE legacy difference: legacy UNION kept several rows per code x transaction when grouped attributes differed
-- (e.g. a code present as both reward and offer with different POS codes / tiers). One row is kept per key,
-- preferring the row with attributed demand, so coupon_usage_key is unique.
qualify row_number() over (
    partition by code, transaction_id
    order by dmd_revenue desc nulls last, loyalty_coupon_id nulls last, reward_name, loyalty_tier
) = 1
