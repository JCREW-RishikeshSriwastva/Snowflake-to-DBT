-- Madewell Insider coupon lifecycle and attributed demand (replaces USP_POPULATE_MADEWELL_COUPON_STATS_AND_USAGE ->
-- RPT."MADEWELL COUPON STATS AND USAGE"). Same three populations as fct_coupon_usage__jc.
-- Grain: one row per coupon code x transaction_id (transaction_id NULL for coupons without a transaction).
with coupons as (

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

reward_events as (

    select * from {{ ref('int_loyalty_reward_events_mw__split_to_codes') }}

),

demand as (

    select * from {{ ref('int_demand_transactions_mw__aggregated_to_orders') }}

),

-- Replaces rpt.customer_snapshot_tier (design D30).
tiers as (

    select loyalty_id, loyalty_tier, fiscalyear, fiscalweek
    from {{ ref('int_loyalty_tiers_mw__ranked_by_loyalty_id') }}

),

calendar as (

    select id, date, fiscal_year, fiscal_week from {{ ref('int_calendar__enriched') }}

),

legacy_rewards as (

    -- NOTE legacy difference: legacy read every brand of T_LOY_TRANS_REWARDS (J.Crew rewards could match Madewell
    -- coupon codes); restricted to BRAND = 'MW', the mirror of the Passport filter (design D36).
    select distinct rewards, transactionid
    from {{ ref('stg_loyalty_jc__trans_rewards') }}
    where brand = 'MW'
      and orderdate <= '{{ var('legacy_loyalty_reward_cutoff') }}'

),

used_after_cutover as (

    select
        rd.id as issue_date_id,
        ts.c_brand as redemption_brand,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier,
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
    left join tiers as csu
        on csu.loyalty_id = c.external_customer_id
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
        ts.c_brand as redemption_brand,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier,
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
    inner join legacy_rewards as r
        on lower(c.code) = lower(r.rewards)
    -- NOTE legacy difference: the issue-date calendar join was INNER (coupons without a resolvable issue date were
    -- dropped); it is a left join so every coupon is reported (completeness check in the design).
    left join calendar as rd
        on rd.id = c.redeemed_date_id
    left join tiers as csu
        on csu.loyalty_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
    left join demand as ts
        on ts.transactionid = r.transactionid
    -- NOTE legacy difference: legacy did not exclude codes already reported by the new-platform branch, so a code
    -- could appear in both; excluded here as in the Passport procedure.
    where not exists (select 1 from used_after_cutover as a where a.code = c.code)
    group by all

),

without_transaction as (

    select distinct
        rd.id as issue_date_id,
        null::varchar as redemption_brand,
        coalesce(csu.loyalty_tier, 'Non-Loyalty') as loyalty_tier,
        c.code,
        c.pos_code as reward_name,
        c.status,
        c.loyalty_coupon_id,
        c.expiration_date_id,
        c.used_date_id,
        -- Legacy coupons used before the reward cut-over keep the used date as transaction date (design D37).
        iff(c.used_date_id <= {{ var('legacy_loyalty_reward_cutoff') }}, c.used_date_id, null) as transaction_date_id,
        null::varchar as organization_id,
        0 as employee_flag,
        c.days_to_usage,
        null::varchar as distribution_channel,
        null::number as status_type,
        null::float as dmd_revenue,
        null::number as dmd_units,
        null::float as dmd_cost_basis,
        null::float as rewards_amount,
        null::varchar as transaction_id
    from coupons as c
    left join calendar as rd
        on rd.id = c.redeemed_date_id
    left join tiers as csu
        on csu.loyalty_id = c.external_customer_id
       and csu.fiscalyear = rd.fiscal_year
       and csu.fiscalweek = rd.fiscal_week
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
    issue_date_id,
    'Madewell' as brand,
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
-- NOTE legacy difference: one row per code x transaction (see fct_coupon_usage__jc).
qualify row_number() over (
    partition by code, transaction_id
    order by dmd_revenue desc nulls last, loyalty_coupon_id nulls last, reward_name, loyalty_tier
) = 1
