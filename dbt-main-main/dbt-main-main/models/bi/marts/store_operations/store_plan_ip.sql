{{
    config(
        materialized='view'
    )
}}



with store_plans as (
select 
store_forecast_date as date,
store_number,
ip_ss,
amount

from {{ ref('store_forecast') }}

)

select 
date,
store_number,
sum(case when ip_ss = 'IP' then amount else 0 end) as plan_r_ip
from store_plans 
group by all 