-- Purchase reward / offer codes per order (CTE ALL_REWARD in PASSPORT COUPON STATS AND USAGE.sql).
-- Grain: order_id x loyalty account x reward_code x pos_code.
with events as (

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

)

select * from reward_codes
union all
select * from offer_codes
