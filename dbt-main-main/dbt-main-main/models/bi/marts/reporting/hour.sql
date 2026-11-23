{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

with time_tbl as 
(
    select * from {{ ref('ref_time_of_day') }}  
),

final as (

    select 
        time_key as "Time Key",
        time as "Time",
        time24 as "Time 24",
        nth_hour24 as "Hour Sort",
        hour_of_day as "Hour",
        hour_of_day24 as "24 Hour",
        hour as "12 Hour",
        am_pm as "AM PM",

        -- this attribute is the label for Intraday report (using the next hour as the label)
        sales_hour as "Sales Hour",

        -- get current hour and minute as reference for other views
        {{ get_today_est('hour') }} as current_hour,
        {{ get_today_est('minute') }} as current_minute

    from time_tbl

    -- only get one row per hour (table has a row per second of the day)
    where minute_of_hour = 0
    and second_of_minute = 0


)

select * from final 
order by "Time Key"

