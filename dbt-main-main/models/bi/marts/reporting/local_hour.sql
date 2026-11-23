{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- localized version of the hour model, so PBI can have two separate dimensions in the Intraday
-- so users can report on either time zone


with time_tbl as 
(
    select * from {{ ref('ref_time_of_day') }}  
),

final as (

    select 
        time_key as "Local Time Key",
        time as "Local Time",
        time24 as "Local Time 24",
        nth_hour24 as "Hour Sort",
        hour_of_day as "Local Hour",
        hour_of_day24 as "Local 24 Hour",
        hour as "Local 12 Hour",
        am_pm as "Local AM PM",
        sales_hour as "Local Sales Hour"

    from time_tbl

    -- only get one row per hour (table has a row per second of the day)
    where minute_of_hour = 0
    and second_of_minute = 0


)

select * from final 
order by 1

