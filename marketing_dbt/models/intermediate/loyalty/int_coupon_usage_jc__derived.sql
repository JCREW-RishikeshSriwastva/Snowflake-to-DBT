{{ config(materialized='ephemeral') }}

-- J.Crew Passport coupon lifecycle and attributed demand. Follows the deployed procedure
-- USP_POPULATE_PASSPORT_COUPON_STATS_AND_USAGE -> RPT."PASSPORT COUPON STATS AND USAGE" (legacy is the source of truth):
-- coupons used after the loyalty cut-over (purchase events), used before it (T_LOY_TRANS_REWARDS) and coupons without a
-- transaction, combined with a plain UNION so every distinct row is kept. Grain: one row per distinct combination.
with snapshot as (

    -- rpt.prd_jc_customers_snapshot: weekly tier history (the seeded / incremental weekly snapshot model).
    select distinct external_customer_id, top_tier_name, fiscalyear, fiscalweek
    from {{ ref('int_loyalty_snapshots_jc__filtered_to_week_end') }}

),

identities as (

    select * from {{ ref('stg_jccc__identities') }}

),

customers as (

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

-- J.Crew credit card identities mapped to master customers (CTE MAP_CUST). Not collapsed: a loyalty id that maps to
-- several master customers / flag combinations keeps one row each, as in the procedure.
map_cust as (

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

-- Purchase reward / offer codes per order (CTE ALL_REWARD).
reward_events as (

    select * from reward_codes
    union all
    select * from offer_codes

),

calendar as (

    select id, date, fiscal_year, fiscal_week from {{ ref('int_calendar__enriched') }}

),

-- Demand / shipped transactions aggregated to order (CTE DMD_TRANS), with the procedure's left joins and its tender flags.
demand as (

    select distinct
        ts.transactionid,
        ts.mastercustomerid,
        ts.c_loyaltyflag,
        ts.c_loyaltytier,
        t.id as transaction_date_id,
        o.type as channel,
        o.c_brand,
        oo.id as organization_id,
        case when c.c_employeeflag = 'Y' and c.c_employeeenddate is not null then 1 else 0 end as employee_flag,
        ts.c_statustypebrand,
        sum(ts.salerevenue) as salerevenue,
        sum(ts.quantity) as quantity,
        sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards,
        ts.c_plccflag as jccc_tender,
        ts.c_cobrandflag as cobrand_flag
    from {{ ref('stg_cdp_jc__transactionsummary') }} as ts
    left join {{ ref('stg_cdp_jc__customersummary') }} as c
        on c.mastercustomerid = ts.mastercustomerid
    left join {{ ref('stg_cdp_jc__organizationsummary') }} as o
        on o.id = ts.organizationid
    left join {{ ref('dim_organization_summary') }} as oo
        on oo.organizationid = ts.organizationid
    left join calendar as t
        on t.date = date(ts.transactiondate)
    where ts.subtype in ('Shipped', 'Demand')
      and t.fiscal_year >= {{ var('coupon_demand_start_fiscal_year') }}
    group by all

),

legacy_rewards as (

    select distinct rewards, distr_chan, transactionid, brand, tier
    from {{ ref('stg_loyalty_jc__trans_rewards') }}
    where brand <> 'MW'
      and orderdate <= '{{ var('legacy_loyalty_reward_cutoff') }}'

),

used_after_cutover as (

    select
        cu.mastercustomerid as mcid,
        rd.id as issue_date_id,
        'JCFA' as brand,
        ts.c_brand as redemption_brand,
        coalesce(
            csu.top_tier_name,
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
        iff(try_to_number(ts.jccc_tender) in (1, 3) or try_to_number(ts.cobrand_flag) = 1, 'Yes', 'No') as jccc_tender,
        iff(cu.c_plccflag = 'Y' or cu.c_cobrandflag = 'Y', 'Yes', 'No') as jccc_cardholder
    from reward_events as r
    left join coupons as c
        on c.loyalty_customer_id = r.loyalty_customer_id
       and c.external_customer_id = r.external_customer_id
       and c.code = r.reward_code
    left join map_cust as cu
        on cu.external_customer_id = c.external_customer_id
    left join demand as ts
        on ts.transactionid = r.order_id
    left join calendar as rd
        on rd.date = date(c.redeemed_at)
    left join snapshot as csu
        on csu.external_customer_id = c.external_customer_id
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
        'JCFA' as brand,
        ts.c_brand as redemption_brand,
        coalesce(
            r.tier,
            case
                when ts.c_loyaltytier like '%GREEN%' then 'Green'
                when ts.c_loyaltytier like '%NAVY%' then 'Navy'
                when ts.c_loyaltytier like '%GOLD%' then 'Gold'
                when ts.c_loyaltytier is null and cs.c_loyaltysignupdate is not null then 'Green'
            end,
            csu.top_tier_name,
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
        iff(try_to_number(ts.jccc_tender) in (1, 3) or try_to_number(ts.cobrand_flag) = 1, 'Yes', 'No') as jccc_tender,
        iff(cu.c_plccflag = 'Y' or cu.c_cobrandflag = 'Y', 'Yes', 'No') as jccc_cardholder
    from (
        select * from coupons
        -- Literal NOT IN, as in the procedure.
        where code not in (select distinct code from used_after_cutover)
    ) as c
    inner join legacy_rewards as r
        on lower(c.code) = lower(r.rewards)
    left join map_cust as cu
        on cu.external_customer_id = c.external_customer_id
    left join demand as ts
        on ts.transactionid = r.transactionid
    left join {{ ref('stg_cdp_jc__customersummary') }} as cs
        on cs.mastercustomerid = ts.mastercustomerid
    left join calendar as rd
        on rd.date = date(c.redeemed_at)
    left join snapshot as csu
        on csu.external_customer_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join calendar as ed
        on ed.date = date(c.expires_at)
    left join calendar as ud
        on ud.date = date(c.used_at)
    group by all

),

coupon_used_but_no_transaction as (

    select distinct
        cu.mastercustomerid as mcid,
        rd.id as issue_date_id,
        'JCFA' as brand,
        null::varchar as redemption_brand,
        coalesce(csu.top_tier_name, 'Non-Loyalty') as loyalty_tier,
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
        iff(cu.c_plccflag = 'Y' or cu.c_cobrandflag = 'Y', 'Yes', 'No') as jccc_cardholder
    from (
        select * from coupons
        where code not in (select distinct code from used_after_cutover)
          and code not in (select distinct code from used_before_cutover)
    ) as c
    left join map_cust as cu
        on cu.external_customer_id = c.external_customer_id
    left join calendar as rd
        on rd.date = date(c.redeemed_at)
    left join snapshot as csu
        on csu.external_customer_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join calendar as ed
        on ed.date = date(c.expires_at)
    left join calendar as ud
        on ud.date = date(c.used_at)

),

unioned as (

    select * from used_before_cutover
    union
    select * from used_after_cutover
    union
    select * from coupon_used_but_no_transaction

)

select
    mcid,
    issue_date_id,
    brand,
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
