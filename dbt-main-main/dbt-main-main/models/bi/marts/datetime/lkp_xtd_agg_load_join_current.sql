{{
  config(
    materialized = "view"
  )
}}


with xtd_load_join as (

    select * from {{ ref('lkp_xtd_agg_load_join') }}  
),


shifted_dates as (

    select 
        fisc_year_week 
    
    from {{ ref('ref_date') }} 
  
    where calendar_date = to_date(convert_timezone('America/New_York',current_timestamp)) - 1 
    and fisc_year_week between 202353 and 202502

),


final as (

    select * 

    from xtd_load_join

    where as_of_date_text = to_date(convert_timezone('America/New_York',current_timestamp)) - 1

    and year_mode in 
        
        (select 'TY'
        union all
        select 'LY' where (select count(*) from shifted_dates) = 0
        union all
        select 'LY SHFT' where (select count(*) from shifted_dates) > 0)
  
)


select * from final