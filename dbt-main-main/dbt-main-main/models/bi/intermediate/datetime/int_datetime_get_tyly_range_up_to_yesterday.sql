{{
  config(
    materialized = "ephemeral"
  )
}}


with dates as (
    
    select
        fisc_year_num,
        date_text,
        calendar_date

    from {{ ref('ref_date') }}
     
    where calendar_date <= {{ get_today_est() }}
),    
    
    ly_fisc_year as (

    select 
        fisc_year_num - 1 as min_fisc_year,
        calendar_date as todays_date
    
    from dates 
    
    where calendar_date = {{ get_today_est() }}

),


date_range as (

    select 
        calendar_date,
        date_text
            
    from dates

    -- get data from LY forward
    inner join ly_fisc_year
    on dates.fisc_year_num >= ly_fisc_year.min_fisc_year

    -- but do not include today
    where dates.calendar_date < ly_fisc_year.todays_date

)

select * from date_range