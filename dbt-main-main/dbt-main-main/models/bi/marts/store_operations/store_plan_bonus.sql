{{
    config(
        materialized='view'
    )
}}
with store_plan_bonus as (
select 
store_plan_date as date,
store_number,
amount
from {{ ref('store_plan') }} 
)

select date, 
store_number,
sum(amount) as bonus_plan_r
from store_plan_bonus 
group by all 