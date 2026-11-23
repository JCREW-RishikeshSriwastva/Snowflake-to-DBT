{{
  config(
    materialized = "ephemeral"
  )
}}


-- this adds basic date attributes, plus some reporting specific attributes
-- many of these attributes are exposed in reporting today, so changing their format is not desirable
-- in the future more attributes could be added to support more formatting requirements


with date_days as 
(
    select * from {{ ref('ref_generate_dates') }}  

),

final as (

    select

    -- Key (integer)
    -- this field is used to do all the joins for the fact tables in reporting
    -- it also allows the use of dummy date records, without real dates, which is needed in reporting

    to_number(year(date) || lpad(month(date),2,0) || lpad(day(date),2,0)) as date_key,


    -- Date

    date as calendar_date,
    date as date_join,
    to_varchar(date_key) as date_text,
    date_key as date_int,
    datediff(day,'2017-01-29',date) + 10001 as date_counter,


    -- Day

    fisc_day_num,
    fisc_year_num * 1000 + fisc_day_num as fisc_year_day,
    'FY' || fisc_year_num || ' D' || lpad(fisc_day_num,3,0) as fisc_year_day_desc,


    -- Year

    fisc_year_num,
    'FY' || fisc_year_num as fisc_year_desc,
    'FY' || substr(fisc_year_num,3,2) as fisc_year_abbr,

    -- this is used in reporting to assist in creating measures (eg. NET R LY, etc)
    case SHIFT_YEAR_OFFSET 
        when 0 then 'TY'
        when 1 then 'LY'
        when 2 then 'LLY'
        when 3 then '3LY'
        when 4 then '4LY'
        else '5LY'
    end as shift_mode,


    -- Half

    case when fisc_day_num < 183 then 1 else 2 end as fisc_half_num,
    'H' || fisc_half_num as fisc_half_desc,
    case when fisc_half_num = 1 then '1st Half' else '2nd Half' end as fisc_half_long_desc,
    fisc_year_num * 10 + fisc_half_num as fisc_year_half,
    fisc_year_desc || ' H' || fisc_half_num as FISC_YEAR_HALF_DESC,
    case when fisc_half_num = 1 then 'Spring' else 'Fall' end as season,
    fisc_year_abbr || ' ' || season as fisc_year_seas,


    -- Qtr

    case when fisc_day_num BETWEEN 1 AND 91 then 1
         when fisc_day_num BETWEEN 92 AND 182 then 2
         when fisc_day_num BETWEEN 183 AND 273 then 3
         else 4
    end as fisc_qtr_num,
    'Q' || fisc_qtr_num as fisc_qtr_desc,
    case fisc_qtr_num 
         when 1 then '1st Qtr' 
         when 2 then '2nd Qtr' 
         when 3 then '3rd Qtr' 
         else '4th Qtr' 
    end as fisc_qtr_long_desc,
    fisc_year_num * 10 + fisc_qtr_num as fisc_year_qtr,
    fisc_year_desc || ' Q' || fisc_qtr_num as fisc_year_qtr_desc,
    fisc_day_num - ((fisc_qtr_num - 1) * 91) as day_of_qtr,
    
    -- the quarter counter is used in reporting, and originally was set up with FY2017 Q1's counter set to 101
    -- this can be revisited if necessary, but the actual counter value does not matter
    -- just used to compare how many qtrs apart are two dates etc. in reporting

    100 + ((fisc_year_num - 2017) * 4) + fisc_qtr_num as qtr_counter,


    -- Period

    case when day_of_qtr BETWEEN 1 AND 28 then 1
        when day_of_qtr BETWEEN 29 AND 63 then 2
        else 3 
    end + ((fisc_qtr_num - 1) * 3) as fisc_period_num,
    'P' || fisc_period_num as fisc_period_desc,
    case fisc_period_num
        when 1 then 'Feb'
        when 2 then 'Mar'
        when 3 then 'Apr'
        when 4 then 'May'
        when 5 then 'Jun'
        when 6 then 'Jul'
        when 7 then 'Aug'
        when 8 then 'Sep'
        when 9 then 'Oct'
        when 10 then 'Nov'
        when 11 then 'Dec'
        when 12 then 'Jan'
    end as fisc_period_desc2,
    'Period ' || lpad(fisc_period_num,2,0) as fisc_period_long_desc,
    fisc_year_num * 100 + fisc_period_num as fisc_year_period,
    fisc_year_desc || ' P' || fisc_period_num as fisc_year_period_desc,

    case when day_of_qtr BETWEEN 1 AND 28 then day_of_qtr
         when day_of_qtr BETWEEN 29 AND 63 then day_of_qtr - 28
         else day_of_qtr - 63 
    end as day_of_period,
    case when day_of_qtr IN (28,63) then 'Y'
         when shift_mode != 'TY' AND day_of_qtr = 91 then 'Y'
         when shift_mode = 'TY' AND day_of_qtr = 91 AND fisc_qtr_num < 4 then 'Y'
         when day_of_qtr = 98 then 'Y'
         else 'N'
    end as last_day_of_period,

    -- similar to qtr counter logic, but for fiscal periods
    1000 + ((fisc_year_num - 2017) * 12) + fisc_period_num as period_counter,


    -- Week

    ceil(fisc_day_num / 7) as fisc_week_num,
    'W' || lpad(fisc_week_num,2,0) as fisc_week_desc,
    'Week ' || lpad(fisc_week_num,2,0) as fisc_week_long_desc,
    fisc_year_num * 100 + fisc_week_num as fisc_year_week,
    fisc_year_desc || ' W' || fisc_week_num as fisc_year_week_desc,
    case when mod(fisc_day_num,7) = 0 then 7 else mod(fisc_day_num,7) end as day_of_week,
    case day_of_week
        when 1 then 'Sun'
        when 2 then 'Mon'
        when 3 then 'Tue'
        when 4 then 'Wed'
        when 5 then 'Thu'
        when 6 then 'Fri'
        when 7 then 'Sat'
    end as day_of_week_name,
    case when day_of_week in (1,7) then 'N' else 'Y' end as week_day,
    ceil(day_of_period / 7) as week_of_month,

    -- similar to qtr counter logic, but for fiscal weeks
    1000 + ceil((date_counter - 10000) / 7) as week_counter


    from date_days

    order by 1

)

select * from final