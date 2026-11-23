{{
  config(
    materialized = "table"
  )
}}

with dates as (

    select * from {{ ref('ref_date') }}  
    
    where pbi_active = 'Y'

),


xtd_types as (

    select * from {{ ref('int_xtd_create_types') }}  

),


date_based_xtds as (

    -- this loads up the date records for all the xtd types that are based on an as of date (one record per date to include in the XTD)
    

    -- the first grouping are week level ranges
    -- looking back at various week's or weeks of dates
    -- two macroes used for the select and inner join to lkp_xtd_type model
    -- but the self join to date table has a different ON clause, so they are just added here in the model
    -- this self join determines the specific dates that should be included in a given XTD type


    {{ create_xtd_date_part1('dates','Y') }}
    on d.week_counter = d2.week_counter
    {{ create_xtd_date_part2('xtd_types','LW','Y','Y') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 1
    {{ create_xtd_date_part2('xtd_types','LW2','Y','Y') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 2
    {{ create_xtd_date_part2('xtd_types','LW3','Y','Y') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 3
    {{ create_xtd_date_part2('xtd_types','LW4','Y','Y') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter
    or d.week_counter = d2.week_counter + 1
    or d.week_counter = d2.week_counter + 2
    or d.week_counter = d2.week_counter + 3
    {{ create_xtd_date_part2('xtd_types','LW1-4','Y','Y') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 4
    or d.week_counter = d2.week_counter + 5
    or d.week_counter = d2.week_counter + 6
    or d.week_counter = d2.week_counter + 7
    {{ create_xtd_date_part2('xtd_types','LW5-8','Y','Y') }}



    -- this next grouping is the classic "to date" XTDs
    -- based on an as-of-date, and a portion of the fiscal calendar
    -- PD (stands for previous day, but just is the daily total for the given as of date)
    -- and WTD, MTD, QTD, STD, YTD


    union all

    {{ create_xtd_date_part1('dates','') }} 
    {{ create_xtd_date_part2('xtd_types','PD','Y','') }}
    

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_week = d2.fisc_year_week
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_types','WTD','Y','') }}


    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_period = d2.fisc_year_period
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_types','MTD','Y','') }}


    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_qtr = d2.fisc_year_qtr
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_types','QTD','Y','') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_half = d2.fisc_year_half
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_types','STD','Y','') }}

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.fisc_year_num = d2.fisc_year_num
    and d2.date_key <= d.date_key
    {{ create_xtd_date_part2('xtd_types','YTD','Y','') }}    


    union all

    -- PQ (previous quarter)
    
    {{ create_xtd_date_part1('dates','Y') }} 
    on d.qtr_counter = d2.qtr_counter + 1
    {{ create_xtd_date_part2('xtd_types','PQ','Y','') }}  



    -- the next 4 XTDs are used in Store Ops and look at the dates over the weekend
    -- this requires multiple passes, depending on the day of the week this model is generated

    -- two for PFRI-SAT

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter
    and d2.day_of_week in (6,7)
    {{ create_xtd_date_part2('xtd_types','PFRI-SAT','Y','') }}  
    and d.day_of_week = 7   

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 1
    and d2.day_of_week in (6,7)
    {{ create_xtd_date_part2('xtd_types','PFRI-SAT','Y','') }}  
    and d.day_of_week <> 7    

  
    -- two for PFRI-SUN
  
    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 1
    and d2.day_of_week in (6,7)
    {{ create_xtd_date_part2('xtd_types','PFRI-SUN','Y','') }}  

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter
    and d2.day_of_week in (1)
    {{ create_xtd_date_part2('xtd_types','PFRI-SUN','Y','') }}   


    -- four for PFRI-MON

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 1
    AND D2.DAY_OF_WEEK IN (6,7)
    {{ create_xtd_date_part2('xtd_types','PFRI-MON','Y','') }}  
    and d.day_of_week > 1 

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    ON D.WEEK_COUNTER = D2.WEEK_COUNTER
    AND D2.DAY_OF_WEEK IN (1,2)
    {{ create_xtd_date_part2('xtd_types','PFRI-MON','Y','') }}  
    and d.day_of_week > 1   

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    ON D.WEEK_COUNTER = D2.WEEK_COUNTER + 2
    AND D2.DAY_OF_WEEK IN (6,7)
    {{ create_xtd_date_part2('xtd_types','PFRI-MON','Y','') }}  
    and d.day_of_week in (1) 

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 1
    and d2.day_of_week in (1,2)
    {{ create_xtd_date_part2('xtd_types','PFRI-MON','Y','') }}  
    and d.day_of_week in (1)  



    -- two for PSAT-SUN
  
    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter + 1
    and d2.day_of_week in (7)
    {{ create_xtd_date_part2('xtd_types','PSAT-SUN','Y','') }}  

    union all

    {{ create_xtd_date_part1('dates','Y') }} 
    on d.week_counter = d2.week_counter
    and d2.day_of_week in (1)
    {{ create_xtd_date_part2('xtd_types','PSAT-SUN','Y','') }}


    union all


    -- the next two XTDs that look back a certain number of days from a given as of date
    -- this requires a different macro to generate the dates to include

    {{ create_xtd_date_last_x('dates','xtd_types','LTM','364') }}
    
    union all

    {{ create_xtd_date_last_x('dates','xtd_types','L7D','6') }}
    and d.day_of_week <> 7 

),


current_xtds as (

    -- now generate the dynamic XTDs date ranges 
    -- based on yesterday and last week (as of last saturday)
    -- using another macro to generate the sql

    {{ create_xtd_date_current('date_based_xtds','xtd_types','Yesterday') }}
   
    union all

    {{ create_xtd_date_current('date_based_xtds','xtd_types','Last Week') }}

),


final as (

    select * from date_based_xtds

    union

    select * from current_xtds


)



select * from final

