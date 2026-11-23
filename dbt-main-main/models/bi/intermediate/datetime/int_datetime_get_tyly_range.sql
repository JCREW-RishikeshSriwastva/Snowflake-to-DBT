{{
  config(
    materialized = "ephemeral"
  )
}}
 

with dates as (

    select 
        fisc_year_num,
        calendar_date,
        date_text,
        date_key

    from {{ ref('ref_date') }}

),


todays_tyly_years as (
    
    select 
        calendar_date as todays_date,
        fisc_year_num as ty_fisc_year,
        fisc_year_num - 1 as ly_fisc_year
        
    from dates
    
    where calendar_date = {{ get_today_est() }}

),


date_range as (

    select 
        calendar_date,
        date_text,
        date_key
            
    from dates

    where fisc_year_num >= (select min(ly_fisc_year) from todays_tyly_years)
    and fisc_year_num <= (select max(ty_fisc_year) from todays_tyly_years)
)

select * from date_range