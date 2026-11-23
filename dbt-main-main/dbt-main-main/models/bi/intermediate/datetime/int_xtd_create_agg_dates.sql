{{
  config(
    materialized = "table"
  )
}}

with dates as (

    select * from {{ ref('ref_date') }}  

),

xtd_agg_types as 
(
    select * from {{ ref('int_xtd_create_agg_types') }}  

),


final as (

    {{ create_xtd_date_part1('dates','Y') }}
    on d.week_counter = case when d.day_of_week = 7 then d2.week_counter else d2.week_counter + 1 end
    {{ create_xtd_date_part2('xtd_agg_types','LW','','') }}

    union all
    
    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_week = d2.fisc_year_week
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_agg_types','WTD','','') }}

    union all
    
    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_period = d2.fisc_year_period
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_agg_types','MTD','','') }}

    union all
    
    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_qtr = d2.fisc_year_qtr
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_agg_types','QTD','','') }}

    union all
    
    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_half = d2.fisc_year_half
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_agg_types','STD','','') }}

    union all
    
    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_num = d2.fisc_year_num
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_agg_types','YTD','','') }}


    order by as_of_date_text,xtd_name_date,date_key

)


select * from final