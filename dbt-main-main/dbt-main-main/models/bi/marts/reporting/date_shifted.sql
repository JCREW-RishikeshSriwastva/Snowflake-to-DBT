{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- this is the date view used in PBI for Stores Ops and Intraday datasets
-- it uses the shifted LY dates for the base LY Date keys, so unshifted LY measures are unavaiable


with dates as 
(
    select * from {{ ref('dim_date_expanded') }}

    where pbi_active = 'Y' 
    and expand_flag = 'N' 

),

current_week_counter as 
(
    select week_counter from dates where calendar_date = current_date
),

final as (

    SELECT
    
        f.date_key as "Date Key"
        ,f.calendar_date as "Date"

        ,f.fisc_year_day as "FY Day Sort"
        ,f.fisc_year_day_desc as "FY Day"
        ,f.fisc_year_desc as "FY"
        ,f.fisc_year_num as "Year"
            
            
        ,case when f.fisc_half_num = 1 then 'Spring' else 'Fall' end as "Season"
        ,f.fisc_half_num as "Season Sort"
        ,f.fisc_year_half as "FY Season Sort"
        ,f.fisc_year_desc || case when f.fisc_half_num = 1 then  ' Spring' else ' Fall' end as "FY Season"

        ,f.fisc_qtr_desc as "Qtr"
        ,f.fisc_year_qtr as "FY Qtr Sort"
        ,f.fisc_year_qtr_desc as "FY Qtr"

        ,f.fisc_period_num as "Period Sort"
        ,f.fisc_period_desc as "Period"
        ,f.fisc_period_desc2 as "Month"
        ,f.fisc_year_period as "FY Period Sort"
        ,f.fisc_year_period_desc as "FY Period"
        ,f.day_of_period as "Day of Period"

        ,f.fisc_week_num as "Week Sort"
        ,f.fisc_week_desc as "Week"
        ,f.fisc_year_week as "FY Week Sort"
        ,f.fisc_year_week_desc as "FY Week"
        ,f.fisc_year_desc || ' ' || f.fisc_period_desc2 || ' Wk ' || f.week_of_month as "FY Month Week"  -- new

        ,f.day_of_week as "Day of Week"
        ,f.day_of_week_name as "Day"
        ,f.week_day as "Week Day"
        ,f.fisc_day_num as "Day of Year"


        -- swapped these to be shifted
        --, f.LY_DATE as "LY Date"
        --, f.LY_DATE_KEY as "LY Date Key"
        --, f.LLY_DATE_KEY  as "LLY Date Key"
        --, f.LY_SHFT_DATE as "LY Date"
        --, f.LY_SHFT_DATE_KEY as "LY Date Key"
        --, f.LLY_SHFT_DATE_KEY  as "LLY Date Key"

        -- Only use shift in the shift related years
        ,case when shift_mode = 'LY' then f.ly_shft_date else ly_date end as "LY Date"
        ,case when shift_mode = 'LY' then f.ly_shft_date_key else ly_date_key end as "LY Date Key"
        ,case when shift_mode = 'LLY' then f.lly_shft_date_key else lly_date_key end as "LLY Date Key"

        ,f.llly_date_key  as "LLLY Date Key"
        ,f.lllly_date_key  as "LLLLY Date Key"

        ,f.ly_shft_date_key as "LY Shift Date Key"
        ,f.lly_shft_date_key as "LLY Shift Date Key"

        ,f.prev_date_key as "BOP Date Key"

        -- swapped these to be shifted
        --, f.LY_PREV_DATE_KEY as "BOP LY Date Key"
        --, f.LLY_PREV_DATE_KEY as "BOP LLY Date Key"
        ,case when shift_mode = 'LY' then f.ly_prev_shft_date_key else ly_prev_date_key end as "BOP LY Date Key"
        ,case when shift_mode = 'LLY' then f.lly_prev_shft_date_key else lly_prev_date_key end as "BOP LLY Date Key"

                
        ,'Y' as "History Mode"
        ,'Y' as "LY Shift Mode"   -- keep for backward compatibility, but not needed

        ,f.date_counter as "Day Counter"
        ,f.week_counter as "Week Counter"
        ,f.period_counter as "Period Counter"
        ,f.qtr_counter as "Qtr Counter"
        ,case when f.week_counter between d2.week_counter - 17 and d2.week_counter then 'Y' else 'N' end as "QSH Weeks"

    from dates f

    cross join current_week_counter d2

)


select * from final