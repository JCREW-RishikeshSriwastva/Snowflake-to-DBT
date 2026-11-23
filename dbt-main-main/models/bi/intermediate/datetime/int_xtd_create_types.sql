{{
  config(
    materialized = "table"
  )
}}


-- this model contains all the XTD names that are ultimately available in the XTD Dimension table
-- each type is available for each valid date in the date dimension
-- as well as two special types (yesterday and last week)

-- first gather date information needed, including last saturday's date

with dates as 
(
    select 
        calendar_date,
        week_counter,
        date_counter,
        day_of_week

    from {{ ref('ref_date') }} 

    where fisc_year_num >= 2017
    and pbi_active = 'Y'

),

week_counter as (

    select 
        week_counter - 1 as last_week_counter
    from dates
    where calendar_date = to_date(convert_timezone('America/New_York',current_timestamp))

),

last_saturday as (

    select 
        calendar_date 
    from dates

    inner join week_counter
    on dates.week_counter = week_counter.last_week_counter
    
    where day_of_week = 7

),


date_based_xtd_types as (

-- now create one record for each date for each type of XTD required (currently 19)
-- use macro create_xtd_type to generate each section
-- this allows a report user to select an XTD based on a given as of date


{{ create_xtd_type('dates','LW','1','Y')}} union all
{{ create_xtd_type('dates','LW2','2','Y')}} union all
{{ create_xtd_type('dates','LW3','3','Y')}} union all
{{ create_xtd_type('dates','LW4','4','Y')}} union all
{{ create_xtd_type('dates','LW1-4','5','Y')}} union all
{{ create_xtd_type('dates','LW5-8','6','Y')}} union all

{{ create_xtd_type('dates','PD','7','')}} union all
{{ create_xtd_type('dates','WTD','8','')}} union all
{{ create_xtd_type('dates','MTD','9','')}} union all
{{ create_xtd_type('dates','QTD','10','')}} union all
{{ create_xtd_type('dates','STD','11','')}} union all
{{ create_xtd_type('dates','YTD','12','')}} union all

{{ create_xtd_type('dates','PQ','13','')}} union all
{{ create_xtd_type('dates','PFRI-SAT','14','')}} union all
{{ create_xtd_type('dates','PFRI-SUN','15','')}} union all
{{ create_xtd_type('dates','PFRI-MON','16','')}} union all
{{ create_xtd_type('dates','PSAT-SUN','17','')}} union all
{{ create_xtd_type('dates','LTM','18','')}} union all
{{ create_xtd_type('dates','L7D','19','')}}

),


-- now create the two special dynamic types (yesterday and last week)
-- these are the ones that change daily (and weekly), and have a basic flag = 'Y'
-- and these will NOT have an as of date in their name, like the ones above do


yesterday_xtd_type as (

    select
        'CURR' as type,
        xtd_name,
        as_of_date,
        'Yesterday' as as_of_date_txt,
        -99999 as as_of_date_sort,
        xtd_name_sort,
        case xtd_name
            when 'PD' then 'PD'
            when 'WTD' then 'WTD'
            when 'MTD' then 'MTD'
            when 'QTD' then 'QTD'
            when 'STD' then 'STD'
            when 'YTD' then 'YTD'
            when 'PQ' then 'PQ'
            when 'PFRI-SAT' then 'PFRI-SAT'
            when 'PFRI-SUN' then 'PFRI-SUN'
            when 'PFRI-MON' then 'PFRI-MON'
            when 'PSAT-SUN' then 'PSAT-SUN'
            when 'LTM' then 'LTM'
            when 'L7D' THEN 'L7D'
        end as xtd_date_name,
        (-99999 * 100) + xtd_name_sort as xtd_name_date_sort, 
        'Y' as basic_xtd
    
    from date_based_xtd_types
    
    where as_of_date = to_date(convert_timezone('America/New_York',current_timestamp)) - 1
    and xtd_name not like 'LW%'
),


last_week_xtd_type as (

    select
        'CURR' as type,
        xtd_name,
        as_of_date,
        'Last Week' as as_of_date_txt,
        -88888 as as_of_date_sort,
        xtd_name_sort,
        case xtd_name
            when 'LW' then 'LW'
            when 'LW2' then 'LW2'
            when 'LW3' then 'LW3'
            when 'LW4' then 'LW4'
            when 'LW1-4' then 'LW1-4'
            when 'LW5-8' then 'LW5-8'
            when 'PD' then 'PD (LW)'    -- change to when 'DAY' then  'DAY (LW)'
            when 'WTD' then 'WTD (LW)'
            when 'MTD' then 'MTD (LW)'
            when 'QTD' then 'QTD (LW)'
            when 'STD' then 'STD (LW)'
            when 'YTD' then 'YTD (LW)'
            when 'PQ' then 'PQ (LW)'
            when 'PFRI-SAT' then 'PFRI-SAT (LW)'
            when 'PFRI-SUN' then 'PFRI-SUN (LW)'
            when 'PFRI-MON' then 'PFRI-MON (LW)'
            when 'PSAT-SUN' then 'PSAT-SUN (LW)'
            when 'LTM' then 'LTM (LW)'
            when 'L7D' THEN 'L7D (LW)'
        end as xtd_date_name,
        (-88888 * 100) + xtd_name_sort as xtd_name_date_sort, 
        'Y' as basic_xtd

    from date_based_xtd_types
    
    inner join last_saturday
    on date_based_xtd_types.as_of_date = last_saturday.calendar_date

    -- skip partial week types
    and xtd_name not in ('PD','PFRI-SAT','PFRI-SUN','PSAT-SUN','PFRI-MON','L7D')
),


final as (

    select * from date_based_xtd_types

    union all

    select * from yesterday_xtd_type

    union all

    select * from last_week_xtd_type


)



select * from final