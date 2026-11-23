{{
  config(
    materialized = "view"
  )
}}

with xtd_load_join as (

    select * from {{ ref('lkp_xtd_agg_load_join') }}  
),


dates as (

    select * from {{ ref('ref_date') }} 

),


shifted_dates as (

    select 
        fisc_year_week 
    
    from dates
  
    where (fisc_week_num = 53 or shift_mode = 'LY' or (shift_mode = 'LLY' and fisc_week_num < 3))
    and calendar_date = to_date(convert_timezone('America/New_York',current_timestamp)) - 1

),


max_ly_dates as (

    select 
        as_of_date_text,
        max(date_key) as max_ly_date_key 
    
    from xtd_load_join
    
    where year_mode = 'LY SHFT'

    group by as_of_date_text

),


ovrd_dates as (

    select 
        as_of_date_text,
        dates.date_key as ovrd_load_date_key
    
    from max_ly_dates
    
    inner join dates
    on max_ly_dates.max_ly_date_key = dates.prev_date_key

),

shifted_dates as (

    select 
        fisc_year_week 
    
    from dates 
    
    where (fisc_week_num = 53 or shift_mode = 'LY' or (shift_mode = 'LLY' and fisc_week_num < 3))
    and calendar_date = to_date(convert_timezone('America/New_York',current_timestamp)) - 1


),


final as (

    select
        xtd_load_join.as_of_date,
        xtd_load_join.as_of_date_text,
        xtd_load_join.year_mode,
        xtd_load_join.xtd_name_date,

        case when year_mode = 'TY' 
                  and xtd_name_date = 'YTD (LW)' 
                  and ovrd_load_date_key > xtd_load_join.load_into_date_key
             then ovrd_load_date_key
             else xtd_load_join.load_into_date_key
        end as load_into_date_key,    

        xtd_load_join.date_key,
        ovrd_dates.ovrd_load_date_key,
        dates.fisc_year_day

    from xtd_load_join

    left outer join ovrd_dates
    on xtd_load_join.as_of_date_text = ovrd_dates.as_of_date_text

    inner join dates
    on xtd_load_join.date_key = dates.date_key

    where xtd_load_join.as_of_date_text = to_date(convert_timezone('America/New_York',current_timestamp)) - 1


    and xtd_load_join.year_mode in (
        
            select 'TY' as year_mode 
            union all
            select 'LY' where (select count(*) from shifted_dates) = 0
            union all
            select 'LY SHFT' where (select count(*) from shifted_dates) > 0

            )

  
)


select * from final