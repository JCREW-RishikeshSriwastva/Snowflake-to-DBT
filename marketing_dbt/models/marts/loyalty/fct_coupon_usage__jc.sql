-- J.Crew Passport coupon lifecycle and attributed demand (replaces USP_POPULATE_PASSPORT_COUPON_STATS_AND_USAGE ->
-- RPT."PASSPORT COUPON STATS AND USAGE"). Union of coupons used on the new loyalty platform (purchase events),
-- coupons used before var('legacy_loyalty_reward_cutoff') (T_LOY_TRANS_REWARDS) and coupons without a transaction.
-- Grain: one row per coupon code x transaction_id (transaction_id NULL for coupons without a transaction).
with coupons as (

    select distinct * from {{ ref('stg_loyalty_jc__coupons') }}

),

reward_events as (

    select * from {{ ref('int_loyalty_reward_events_jc__split_to_codes') }}

),

demand as (

    select * from {{ ref('int_demand_transactions_jc__aggregated_to_orders') }}

),

cardholders as (

    -- NOTE legacy difference: legacy joined MAP_CUST directly and fanned out coupons whose loyalty id maps to several
    -- master customers / flag combinations; one row per loyalty id is kept (highest master id, any-card flag).
    select
        external_customer_id,
        max(mastercustomerid) as mastercustomerid,
        max(c_plccflag = 'Y' or c_cobrandflag = 'Y') as is_cardholder
    from {{ ref('int_jccc_identities__mapped_to_customers') }}
    group by external_customer_id

),

-- Replaces rpt.customer_jc_snapshot_tier (design D30).
tiers as (

    select loyalty_id, loyalty_tier, fiscalyear, fiscalweek
    from {{ ref('int_loyalty_tiers_jc__ranked_by_loyalty_id') }}

),

calendar as (

    select id, date, fiscal_year, fiscal_week from {{ ref('int_calendar__enriched') }}

),

legacy_rewards as (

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
