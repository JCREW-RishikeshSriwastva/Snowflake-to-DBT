{{
    config(
        materialized='view'
    )
}}

select 
date,
store_number,
sum(jccc_applications_goals) as jccc_application_goals
from {{ ref('stg_sharepoint__jccc_applications_goals') }}
group by all 