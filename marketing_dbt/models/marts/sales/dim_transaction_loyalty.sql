-- Transaction loyalty junk dimension, both programs (replaces USP_POPULATE_TRANSACTION_LOYALTY_ADHOC ->
-- RPT."Transaction - Loyalty Adhoc"). Madewell keys carry an 'MW' suffix in the hash so the programs never collide.
-- Grain: one row per hashkey_loyalty.
with mw as (

    select distinct t.c_loyaltyflag, t.c_loyaltypointsredeemedflag, t.c_loyaltytier, t.c_offersposcodes, t.c_offersredeemed, t.c_offersredeemedflag, t.c_rewardscodes, t.c_rewardsredeemed, t.c_rewardsredeemedflag
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    where year(t.transactiondate) >= {{ var('junk_dimension_start_fiscal_year') }}

),

jc as (

    select distinct t.c_loyaltyflag, t.c_loyaltypointsredeemedflag, t.c_loyaltytier, t.c_offersposcodes, t.c_offersredeemed, t.c_offersredeemedflag, t.c_rewardscodes, t.c_rewardsredeemed, t.c_rewardsredeemedflag
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = to_date(t.transactiontimestamp)
    where c.fiscal_year >= {{ var('junk_dimension_start_fiscal_year') }}

),

mw_labelled as (

    select
        *,
        case
            when upper(c_loyaltytier) like '%INSIDER%' then 'Insider'
            when upper(c_loyaltytier) like '%STAR%' then 'Star'
            when upper(c_loyaltytier) like '%ICON+%' then 'Icon'
            when upper(c_loyaltytier) like '%ICON%' then 'Icon'
            else 'Non-Loyalty'
        end as loyalty_sub_tier,
        case
            when upper(c_loyaltytier) like '%INSIDER%' then 'Insider'
            when upper(c_loyaltytier) like '%STAR%' then 'Star'
            when upper(c_loyaltytier) like '%ICON+%' then 'Icon+'
            when upper(c_loyaltytier) like '%ICON%' then 'Icon'
            else 'Non-Loyalty'
        end as loyalty_tier,
        case loyalty_tier when 'Insider' then 1 when 'Star' then 2 when 'Icon' then 3 when 'Icon+' then 4 when 'Non-Loyalty' then 5 end as loyalty_tier_sort,
        case loyalty_sub_tier when 'Insider' then 1 when 'Star' then 2 when 'Icon' then 3 when 'Non-Loyalty' then 5 end as loyalty_sub_tier_sort,
        -- NOTE legacy difference: legacy matched the raw tier case-sensitively (IN ('INSIDER', ...)); mixed-case
        -- values now count as loyalty transactions (design D19).
        upper(c_loyaltytier) in ('INSIDER', 'STAR', 'ICON', 'ICON+') as is_loyalty_tier,
        {{ legacy_hash_key(['c_loyaltyflag', 'c_loyaltypointsredeemedflag', 'c_loyaltytier', 'c_offersposcodes', 'c_offersredeemed', 'c_offersredeemedflag', 'c_rewardscodes', 'c_rewardsredeemed', 'c_rewardsredeemedflag'], trailing='MW') }} as hashkey_loyalty
    from mw

),

jc_labelled as (

    select
        *,
        case
            when upper(c_loyaltytier) like '%GREEN%' then 'Green'
            when upper(c_loyaltytier) like '%NAVY%' then 'Navy'
            when upper(c_loyaltytier) like '%GOLD%' then 'Gold'
            else 'Non-Loyalty'
        end as loyalty_sub_tier,
        loyalty_sub_tier as loyalty_tier,
        case loyalty_tier when 'Green' then 6 when 'Navy' then 7 when 'Gold' then 8 when 'Non-Loyalty' then 5 end as loyalty_tier_sort,
        loyalty_tier_sort as loyalty_sub_tier_sort,
        -- NOTE legacy difference: case-insensitive match (design D19), see MW branch.
        upper(c_loyaltytier) in ('GREEN', 'NAVY', 'GOLD') as is_loyalty_tier,
        {{ legacy_hash_key(['c_loyaltyflag', 'c_loyaltypointsredeemedflag', 'c_loyaltytier', 'c_offersposcodes', 'c_offersredeemed', 'c_offersredeemedflag', 'c_rewardscodes', 'c_rewardsredeemed', 'c_rewardsredeemedflag']) }} as hashkey_loyalty
    from jc

),

unioned as (

    select * from mw_labelled
    union all
    select * from jc_labelled

)

select distinct
    iff(c_loyaltyflag is not null, 'Yes', 'No') as loyalty_flag,
    iff(c_loyaltypointsredeemedflag = 'Y', 'Yes', 'No') as loyalty_points_redeemed_flag,
    loyalty_sub_tier,
    loyalty_tier,
    loyalty_tier_sort,
    iff(loyalty_tier = 'Non-Loyalty', 'Non-Loyalty', 'Loyalty') as loyalty_non_loyalty,
    loyalty_sub_tier_sort,
    lower(trim(c_offersposcodes)) as offer_pos_codes,
    c_offersredeemed as offers_redeemed,
    iff(c_offersredeemedflag = 'Y', 'Yes', 'No') as offer_redeemed_flag,
    c_rewardscodes as reward_codes,
    c_rewardsredeemed as rewards_redeemed,
    iff(c_rewardsredeemedflag = 'Y', 'Yes', 'No') as rewards_redeemed_flag,
    hashkey_loyalty,
    iff(is_loyalty_tier, 'Yes', 'No') as transaction_loyalty_flag,
    iff(c_offersredeemedflag = 'Y', 1, 2) as offer_redeemed_flag_sort,
    iff(c_rewardsredeemedflag = 'Y', 1, 2) as rewards_redeemed_flag_sort,
    iff(is_loyalty_tier, 1, 2) as transaction_loyalty_flag_sort
from unioned
