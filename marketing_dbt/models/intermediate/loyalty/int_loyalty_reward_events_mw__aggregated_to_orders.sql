-- Orders that redeemed at least one purchase reward (CTE CTE_Rewards in Adhoc_Transaction_MW.sql).
-- Grain: one row per order_id.
select distinct e.order_id
from {{ ref('stg_loyalty_mw__events') }} as e,
    lateral split_to_table(e.reward_code, ',') as t
where e.order_id is not null
  and e.reward_code is not null
  and e.type = 'purchase'
