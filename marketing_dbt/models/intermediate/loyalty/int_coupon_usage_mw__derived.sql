{{ config(materialized='ephemeral') }}

-- Madewell Insider coupon lifecycle and attributed demand. Follows the deployed procedure
-- USP_POPULATE_MADEWELL_COUPON_STATS_AND_USAGE -> RPT."MADEWELL COUPON STATS AND USAGE" (legacy is the source of truth):
-- three populations (used after the loyalty cut-over via purchase events, used before it via T_LOY_TRANS_REWARDS, and coupons
-- without a transaction) combined with a plain UNION, so every distinct row is kept. Grain: one row per distinct combination.
with snapshot as (

    -- rpt.prd_mw_customers_snapshot: weekly tier history (the seeded / incremental weekly snapshot model).
    select external_customer_id, top_tier_name, fiscalyear, fiscalweek
    from {{ ref('int_loyalty_snapshots_mw__filtered_to_week_end') }}

),

coupons as (

    select distinct
        code,
        pos_code,
        status,
        loyalty_coupon_id,
        to_number(to_varchar(redeemed_at, 'YYYYMMDD')) as redeemed_date_id,
        to_number(to_varchar(used_at, 'YYYYMMDD')) as used_date_id,
        external_customer_id,
        loyalty_customer_id,
        to_number(to_varchar(expires_at, 'YYYYMMDD')) as expiration_date_id,
        datediff('day', redeemed_at, used_at) as days_to_usage
    from {{ ref('stg_loyalty_mw__coupons') }}

),

events as (

    select * from {{ ref('stg_loyalty_mw__events') }}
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
        null::varchar as pos_code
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
        trim(l.value) as pos_code
    from events as e,
        lateral split_to_table(e.offers_redeemed, ',') as t,
        lateral split_to_table(e.offer_pos_code, ',') as l
    where t.index = l.index
      and trim(t.value) is not null

),

-- Purchase reward / offer codes per order (CTE ALL_REWARD). Grain: order_id x loyalty account x reward_code x pos_code.
reward_events as (

    select * from reward_codes
    union
    select * from offer_codes

),

transactions as (

    select * from {{ ref('stg_cdp_mw__transactionsummary') }}
    where subtype in ('Shipped', 'Demand')
      and transactiontimestampfk >= {{ var('coupon_demand_start_date_id_mw') }}

),

calendar as (

    select id, date, fiscal_year, fiscal_week from {{ ref('int_calendar__enriched') }}

),

-- Demand / shipped Madewell transactions aggregated to order (CTE DMD_TRANS). Inner joins to customer summary, organization
-- summary and RPT."ORGANIZATION SUMMARY" exactly as the procedure (orders without a match are dropped).
demand as (

    select
        ts.transactionid,
        ts.mastercustomerid,
        substr(ts.c_loyaltyflag, 5) as loyalty_id,
        ts.c_loyaltytier,
        ts.transactiontimestampfk as transaction_date_id,
        case when o.type = 'Digital' then 'Direct' when o.type = 'Physical' then 'Retail' end as channel,
        o.c_brand,
        oo.id as organization_id,
        case when c.c_employeeflag = 'Y' and c.c_employeeenddate is not null then 1 else 0 end as employee_flag,
        case ts.c_statustype when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
        sum(ts.salerevenue) as salerevenue,
        sum(ts.quantity) as quantity,
        sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards
    from transactions as ts
    inner join {{ ref('stg_cdp_mw__customersummary') }} as c
        on c.mastercustomerid = ts.mastercustomerid
    inner join {{ ref('stg_cdp_mw__organizationsummary') }} as o
        on o.id = ts.organizationid
    inner join {{ ref('dim_organization_summary') }} as oo
        on oo.organizationid = ts.organizationid
    group by all

),

pre_events_mapping as (

    select distinct rewards, distr_chan, transactionid, brand
    from {{ ref('stg_loyalty_jc__trans_rewards') }}
    where orderdate <= '{{ var('legacy_loyalty_reward_cutoff') }}'

),

used_after_cutover as (

    select
        rd.id as issue_date_id,
        'Madewell' as brand,
        ts.c_brand as redemption_brand,
        coalesce(csu.top_tier_name, 'Non-Loyalty') as loyalty_tier,
        coalesce(c.code, r.order_id) as code,
        coalesce(c.pos_code, r.pos_code) as reward_name,
        c.status,
        c.loyalty_coupon_id,
        c.expiration_date_id,
        c.used_date_id,
        td.id as transaction_date_id,
        ts.organization_id,
        ts.employee_flag,
        c.days_to_usage,
        ts.channel as distribution_channel,
        ts.status_type,
        sum(iff(r.reward_code is not null, ts.salerevenue, null)) as dmd_revenue,
        sum(iff(r.reward_code is not null, ts.quantity, null)) as dmd_units,
        sum(iff(r.reward_code is not null, ts.costbasis, null)) as dmd_cost_basis,
        sum(iff(r.reward_code is not null, ts.rewards, null)) as rewards_amount,
        ts.transactionid as transaction_id
    from reward_events as r
    left join coupons as c
        on c.loyalty_customer_id = r.loyalty_customer_id
       and c.external_customer_id = r.external_customer_id
       and c.code = r.reward_code
    left join calendar as rd
        on rd.id = c.redeemed_date_id
    left join snapshot as csu
        on csu.external_customer_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join demand as ts
        on ts.transactionid = r.order_id
       and ts.loyalty_id = r.external_customer_id
    left join calendar as td
        on td.date = date(r.transaction_date)
    group by all

),

used_before_cutover as (

    select
        rd.id as issue_date_id,
        'Madewell' as brand,
        ts.c_brand as redemption_brand,
        coalesce(csu.top_tier_name, 'Non-Loyalty') as loyalty_tier,
        c.code,
        c.pos_code as reward_name,
        c.status,
        c.loyalty_coupon_id,
        c.expiration_date_id,
        c.used_date_id,
        ts.transaction_date_id,
        ts.organization_id,
        ts.employee_flag,
        c.days_to_usage,
        ts.channel as distribution_channel,
        ts.status_type,
        sum(iff(r.rewards is not null, ts.salerevenue, null)) as dmd_revenue,
        sum(iff(r.rewards is not null, ts.quantity, null)) as dmd_units,
        sum(iff(r.rewards is not null, ts.costbasis, null)) as dmd_cost_basis,
        sum(iff(r.rewards is not null, ts.rewards, null)) as rewards_amount,
        ts.transactionid as transaction_id
    from coupons as c
    inner join pre_events_mapping as r
        on lower(c.code) = lower(r.rewards)
    inner join calendar as rd
        on rd.id = c.redeemed_date_id
    left join snapshot as csu
        on csu.external_customer_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join demand as ts
        on ts.transactionid = r.transactionid
    group by all

),

coupons_without_transaction as (

    select c.*
    from coupons as c
    where not exists (
        select 1
        from (select code from used_after_cutover union select code from used_before_cutover) as m
        where m.code = c.code
    )

),

coupon_used_but_no_transaction as (

    select distinct
        rd.id as issue_date_id,
        'Madewell' as brand,
        null::varchar as redemption_brand,
        coalesce(csu.top_tier_name, 'Non-Loyalty') as loyalty_tier,
        c.code,
        c.pos_code as reward_name,
        c.status,
        c.loyalty_coupon_id,
        c.expiration_date_id,
        c.used_date_id,
        iff(c.used_date_id <= {{ var('legacy_loyalty_reward_cutoff') }}, c.used_date_id, null) as transaction_date_id,
        null::number as organization_id,
        0 as employee_flag,
        c.days_to_usage,
        null::varchar as distribution_channel,
        null::number as status_type,
        null::float as dmd_revenue,
        null::number as dmd_units,
        null::float as dmd_cost_basis,
        null::float as rewards_amount,
        null::varchar as transaction_id
    from coupons_without_transaction as c
    inner join calendar as rd
        on rd.id = c.redeemed_date_id
    left join snapshot as csu
        on csu.external_customer_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week

),

unioned as (

    select * from used_before_cutover
    union
    select * from used_after_cutover
    union
    select * from coupon_used_but_no_transaction

)

select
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
    transaction_id
from unioned
