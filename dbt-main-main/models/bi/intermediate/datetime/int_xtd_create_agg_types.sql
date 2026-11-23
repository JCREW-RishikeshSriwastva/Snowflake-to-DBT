{{
  config(
    materialized = "table"
  )
}}


-- this model is the first step in creating models used to aggregate daily data into aggregate tables based on XTD names (WTD, MTD, YTD etc)

with dates as (
    
    select 
        week_counter,
        date_counter,
        calendar_date,
        day_of_week

    from {{ ref('ref_date') }}  
),


saturdays as (
    
    select 
        week_counter,
        calendar_date 
    
    from dates
    
    where day_of_week = 7 
),


basic_xtds as (

    -- get the XTD types that will be ultimately loaded into the XTD agg tables
    -- only include the dynamic ones (basic_xtd = 'Y') and only for heavily used XTDs
    -- if new XTD types are requested to be added to the XTD agg tables, then the where clause 
    -- will need to be updated

    select distinct 
        xtd_name,
        xtd_name_date 
    
    from {{ ref('int_xtd_create_types') }}
    
    where basic_xtd = 'Y'
    and xtd_name in ('LW','WTD','MTD','QTD','STD','YTD','WTD (LW)','MTD (LW)','QTD (LW)','STD (LW)','YTD (LW)')

),

prev_sats as (

    select 
        dates.calendar_date,
        dates.day_of_week,
        case when dates.day_of_week = 7 
             then dates.calendar_date 
             else saturdays.calendar_date 
        end as prev_saturday
    
    from dates

    inner join saturdays 
    on dates.week_counter = saturdays.week_counter + 1

),


final as (

    select 
        'DATE' as type,
        basic_xtds.xtd_name as xtd_name,
        
        case when basic_xtds.xtd_name_date like '%LW%' 
             then prev_sats.prev_saturday
             else dates.calendar_date 
        end as as_of_date,
        
        to_varchar(dates.calendar_date) as as_of_date_text, 
        
        dates.date_counter * -1 as as_of_date_sort, 
        1 as xtd_name_sort, 
        basic_xtds.xtd_name_date, 
        (as_of_date_sort * 100) + xtd_name_sort as xtd_name_date_sort, 
        
        'N' as basic_xtd

    from dates

    cross join basic_xtds

    left outer join prev_sats
    on dates.calendar_date = prev_sats.calendar_date

    -- only do for today and yesterday, so this will work if xtd job runs before or after midnight
    where dates.calendar_date between to_date(convert_timezone('America/New_York',current_timestamp)) - 1 
                     and to_date(convert_timezone('America/New_York',current_timestamp))


    order by as_of_date_text,xtd_name

)


select * from final