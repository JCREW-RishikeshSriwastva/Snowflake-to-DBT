{{
  config(
    materialized = "table",
    persist_docs={"columns": true}
  )
}}


-- this table expands on the base dim_date table by adding extra rows to the table to support use cases for reporting
-- records with blank dates and dummy date keys (using date keys outside our int_generate_dates model) are added with appropriate
-- attributes to be used by PBI measures


with ref_date_tbl as 
(
    select * from {{ ref('ref_date') }}

),

first_week_days as (

    select *,
        case shift_mode
            when 'LY' then fisc_year_num - 1 
            when 'LLY' then fisc_year_num - 2 
            when '3LY' then fisc_year_num - 3 
            when '4LY' then fisc_year_num - 4
            when '5LY' then fisc_year_num - 5
            else 0
        end as fisc_year_join 
        from ref_date_tbl
        where fisc_week_num = 1
        and shift_mode not in ('TY')
        and fisc_year_num > 2017

),

week_53_days as (

    select * from ref_date_tbl
    where fisc_week_num = 53
    and fisc_year_num > 2016

),



expanded_rows as (

    select 

    -- Key (just use date from 20 years ago as a dummy date, which is not found in the dim_date table)

    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as date_key,


    -- Date

    null as calendar_date,
    dateadd('year',-20,d.calendar_date) as date_join,
    null as date_text,
    null as date_int,
    null as date_counter,


    -- Day

    d2.fisc_day_num as fisc_day_num,
    d.fisc_year_num * 1000 + d2.fisc_day_num as fisc_year_day,
    'FY' || d.fisc_year_num || ' D' || lpad(d2.fisc_day_num,3,0) as fisc_year_day_desc,


    -- Year

    d.fisc_year_num,
    d.fisc_year_desc as fisc_year_desc,
    d.fisc_year_abbr as fisc_year_abbr,
    d.shift_mode as shift_mode,


    -- Half

    2 as fisc_half_num,
    'H2' as fisc_half_desc,
    '2nd Half' as fisc_half_long_desc,
    d.fisc_year_num * 10 + 2 as fisc_year_half,
    d.fisc_year_desc || ' H2' as fisc_year_half_desc,
    d2.season as season,
    d.fisc_year_abbr || ' ' || d2.season as fisc_year_seas,


    -- Qtr

    4 as fisc_qtr_num,
    'Q4' as fisc_qtr_desc,
    '4th Qtr' as fisc_qtr_long_desc,
    d.fisc_year_num * 10 + 4 as fisc_year_qtr,
    d.fisc_year_desc || ' Q4' as fisc_year_qtr_desc,
    d2.day_of_qtr as day_of_qtr,
    100 + ((d.fisc_year_num - 2017) * 4) + 4 as qtr_counter,


    -- Period

    12 as fisc_period_num,
    'P12' as fisc_period_desc,
    'Jan' as fisc_period_desc2,
    'Period 12' as fisc_period_long_desc,
    d.fisc_year_num * 100 + 12 as fisc_year_period,
    d.fisc_year_desc || ' P12' as fisc_year_period_desc,

    d2.day_of_period as day_of_period,
    case when d2.day_of_qtr = 98 then 'Y'
        else 'N'
    end as last_day_of_period,
    1000 + ((d.fisc_year_num - 2017) * 12) + 12 as period_counter,


    -- Week

    53 as fisc_week_num,
    'W53' as fisc_week_desc,
    'Week 53' as fisc_week_long_desc,
    d.fisc_year_num * 100 + 53 as fisc_year_week,
    d.fisc_year_desc || ' W53' as fisc_year_week_desc,
    d2.day_of_week as day_of_week,
    case d2.day_of_week
        when 1 then 'Sun'
        when 2 then 'Mon'
        when 3 then 'Tue'
        when 4 then 'Wed'
        when 5 then 'Thu'
        when 6 then 'Fri'
        when 7 then 'Sat'
    end as day_of_week_name,
    case when d2.day_of_week IN (1,7) then 'N' else 'Y' end as week_day,
    5 as week_of_month,
    null as week_counter,


    -- PBI Flags

    'Y' as expand_flag,
    case when d.fisc_year_num < (select fisc_year_num + 2 from ref_date_tbl where calendar_date = current_date) then 'Y' else 'N' end as pbi_active,



    -- Date Keys and Date Shift Attr

    case when d.shift_mode = 'LY'
        then d2.date_key
        else to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) 
    end as ly_date_key,

    case when d.shift_mode = 'LY'
        then d2.calendar_date
        else null
    end as ly_date,

    case when d.shift_mode = 'LLY'
        then d2.date_key
        else to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) 
    end as lly_date_key,

    case when d.shift_mode = 'LLY'
        then d2.calendar_date
        else null 
    end as lly_date,

    case when d.shift_mode = '3LY'
        then d2.date_key
        else to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) 
    end as llly_date_key,

    case when d.shift_mode = '3LY'
        then d2.calendar_date
        else null 
    end as llly_date,

    case when d.shift_mode = '4LY'
        then d2.date_key
        else to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) 
    end as lllly_date_key,

    case when d.shift_mode = '4LY'
        then d2.calendar_date
        else null 
    end as lllly_date,

    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as ly_shft_date_key,
    null as ly_shft_date,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as lly_shft_date_key,
    null as lly_shft_date,

    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as prev_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as ly_prev_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as lly_prev_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as llly_prev_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as lllly_prev_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as ly_prev_shft_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as lly_prev_shft_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as next_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as ly_next_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as lly_next_date_key,
    'Q4' as qtr_shft,
    'P12' as period_shft,
    'W53' as week_shft,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as date_attr_ly_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as date_attr_ly_prev_date_key,
    to_number(year(dateadd('year',-20,d.calendar_date)) || lpad(month(dateadd('year',-20,d.calendar_date)),2,0) || lpad(day(dateadd('year',-20,d.calendar_date)),2,0)) as date_attr_lly_date_key,
    null as batch_key,
    null as create_timestamp,
    null as update_timestamp


    from first_week_days d

    inner join week_53_days d2

    on d.fisc_year_join = d2.fisc_year_num
    and d.fisc_day_num + 364 = d2.fisc_day_num


),

final as (

    select * from ref_date_tbl

    union all

    select * from expanded_rows 

)

select * from final
order by fisc_year_num, fisc_day_num