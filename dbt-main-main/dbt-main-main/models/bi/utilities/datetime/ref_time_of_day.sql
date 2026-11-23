{{
  config(
    materialized = "table",
    persist_docs={"columns": true}
  )
}}


-- this creates the time of day table which is the basis for any reporting dimension
-- currently is grained down to the second of the day
-- downstream models can use it to create upper grain (eg hour) dimensions


with time_bas as 
(
    select * from {{ ref('ref_generate_time') }}  
),

final as (

    select 
    time_key,
    hour_pad_ampm || ':' || minute_pad || ':' || second_pad || ' ' || ampm as time,
    hour_pad || ':' || minute_pad || ':' || second_pad as time24,
    hour_ampm || ' ' || ampm as hour_of_day,
    hour as hour_of_day24,
    minute as minute_of_hour,
    second as second_of_minute,
    hour_pad as hour_pad24,
    minute_pad,
    second_pad,
    rpad(hour_pad,6,'0') as hour_of_day24pad,
    hour_pad || minute_pad || second_pad as time24_txt,
    hour_ampm as hour,
    hour_pad_ampm as hour_pad,
    ampm as am_pm,
    hour + 1 as nth_hour24,
    lpad(hour,3,'0') as hour24_pad3,
    case when hour < 11 then hour + 1 || ' AM'
        when hour = 11 then '12 PM' 
        when hour between 12 and 22 then hour + 1 - 12 || ' PM'
        else '12 AM'
    end as sales_hour

    from time_bas

)

select * from final 
order by time_key