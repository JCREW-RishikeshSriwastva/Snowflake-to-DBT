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

-- Purchase reward / offer codes per order (CTE ALL_REWARD in MADEWELL COUPON STATS AND USAGE.sql).
-- Grain: order_id x loyalty account x reward_code x pos_code.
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

-- Demand / shipped Madewell transactions aggregated to order (CTE DMD_TRANS in MADEWELL COUPON STATS AND USAGE.sql).
-- Grain: one row per transactionid (plus the order-level attributes it is grouped by).
-- NOTE legacy difference: legacy inner-joined CUSTOMERSUMMARY, ORGANIZATIONSUMMARY and RPT."ORGANIZATION SUMMARY",
-- silently dropping orders without a match; these are left joins now (design D37, as in the Passport procedure).
demand as (

    select
        ts.transactionid,
        ts.mastercustomerid,
        substr(ts.c_loyaltyflag, 5) as loyalty_id,
        ts.c_loyaltytier,
        ts.transactiontimestampfk as transaction_date_id,
        case when o.type = 'Digital' then 'Direct' when o.type = 'Physical' then 'Retail' end as channel,
        o.c_brand,
        o.id as organization_id,
        -- NOTE legacy difference: employee status as of the transaction date (design D08); legacy used
        -- c_employeeflag = 'Y' AND end date not null.
        iff(c.c_employeeflag = 'Y'
            and date(c.c_employeestartdate) <= t.date
            and (c.c_employeeenddate is null or date(c.c_employeeenddate) >= t.date), 1, 0) as employee_flag,
        case ts.c_statustype when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as status_type,
        sum(ts.salerevenue) as salerevenue,
        sum(ts.quantity) as quantity,
        sum(ts.costbasis) as costbasis,
        max(ts.c_rewardsredeemed) as rewards
    from transactions as ts
    left join calendar as t
        on t.id = ts.transactiontimestampfk
    left join {{ ref('stg_cdp_mw__customersummary') }} as c
        on c.mastercustomerid = ts.mastercustomerid
    left join {{ ref('stg_cdp_mw__organizationsummary') }} as o
        on o.id = ts.organizationid
    group by all

),

-- Replaces rpt.customer_snapshot_tier (design D30).
tiers as (

    select loyalty_id, loyalty_tier, fiscalyear, fiscalweek
    from {{ ref('int_loyalty_tiers_mw__ranked_by_loyalty_id') }}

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
    inner join calendar as rd  -- legacy: inner join (coupons without a redeem date are dropped)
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
