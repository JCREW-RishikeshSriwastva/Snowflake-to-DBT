{{
  config(
    materialized = "view"
  )
}}


with xtd_agg_dates as (

    select * from {{ ref('int_xtd_create_agg_dates_min_max') }}  

),


inv_xtds as (

    {{ create_xtd_agg_load_join_inv('TY','BOP','min_prev_xtd_date_key','xtd_agg_dates') }} union all
    {{ create_xtd_agg_load_join_inv('TY','EOP','max_xtd_date_key','xtd_agg_dates') }} union all
    {{ create_xtd_agg_load_join_inv('LY','BOP','min_ly_prev_xtd_date_key_uns','xtd_agg_dates') }} union all
    {{ create_xtd_agg_load_join_inv('LY','EOP','max_ly_xtd_date_key_uns','xtd_agg_dates') }} union all
    {{ create_xtd_agg_load_join_inv('LY SHFT','BOP','min_ly_prev_xtd_date_key','xtd_agg_dates') }} union all
    {{ create_xtd_agg_load_join_inv('LY SHFT','EOP','max_ly_xtd_date_key','xtd_agg_dates') }}


 ),


shifted_dates as (

    select 
        fisc_year_week 
    
    from {{ ref('ref_date') }} 
  
    where calendar_date = to_date(convert_timezone('America/New_York',current_timestamp)) - 1 
    and fisc_year_week between 202353 and 202502

),


final as (

    select * from inv_xtds

    -- for current run date only
    where as_of_date_text = to_varchar(to_date(convert_timezone('America/New_York',current_timestamp)) - 1)

    
    -- Only take sections based on fisc year week we are in, always need TY and LY, but LY SHFT only when LY is the shifted calendar
    and year_mode in (
        select 'TY'
        union all
        select 'LY' 
        union all
        select 'LY SHFT' where (select count(*) from shifted_dates) > 0
    )
  
)


select * from final