{{
    config(
        materialized='view'
    )
}}

select 
event_date::date as date, 
store_number,
event_type,
sum(event_sales) as event_sales,
count(*) as number_of_events        
from {{ ref('stg_sharepoint__event_tracker') }}
where event_type is not null and event_sales is not null
group by all 