{{
  config(
    materialized = "view"
  )
}}

with dates as (

    select * from {{ ref('ref_date') }}  
),


xtd_agg_dates as (

    select * from {{ ref('int_xtd_create_agg_dates') }}  

),


xtds_with_ly as (

    -- get the basic fields plus the ly date 
    
    select 
        xtd_agg_dates.*, 
        dates.ly_date_key, 
        dates.ly_shft_date_key,
        dates.fisc_week_num
    
    from xtd_agg_dates

    inner join dates
    on xtd_agg_dates.date_key = dates.date_key

),

xtds_with_min_max as (

    -- get the min and max dates for each xtd range
    
    select
        as_of_date, 
        as_of_date_text,
        xtd_name_date,
        xtd_name_sort,

        min(xtd_agg_dates.date_key) as min_xtd_date_key,
        max(xtd_agg_dates.date_key) as max_xtd_date_key,
        min(case when fisc_week_num < 53 then ly_date_key else null end) as min_ly_xtd_date_key,
        max(case when fisc_week_num < 53 then ly_date_key else null end) as max_ly_xtd_date_key,
        
        min(prev_date_key) as min_prev_xtd_date_key,
        max(prev_date_key) as max_prev_xtd_date_key,
        min(case when fisc_week_num < 53 then ly_prev_date_key else null end) as min_ly_prev_xtd_date_key,
        max(ly_prev_date_key) as max_ly_prev_xtd_date_key,
        
        -- add shifted min/max (2012 is considerd the oldest good date, as we use dummy date keys, starting in 2003 backwards)
        min(case when ly_shft_date_key > 20120000 then ly_shft_date_key else null end) as min_ly_shft_xtd_date_key,
        max(ly_shft_date_key) as max_ly_shft_xtd_date_key,
        min(ly_prev_shft_date_key) as min_ly_prev_shft_xtd_date_key,
        max(ly_prev_shft_date_key) as max_ly_prev_shft_xtd_date_key

    from xtd_agg_dates
    
    inner join dates
    on xtd_agg_dates.date_key = dates.date_key

    group by as_of_date,as_of_date_text,xtd_name_date,xtd_name_sort
    order by as_of_date,as_of_date_text,xtd_name_date,xtd_name_sort 

),

xtd_ly_min_max_join as (

    -- now join the min/max with the xtd agg dates with ly

    select 
        x.type,
        x.as_of_date,
        x.as_of_date_text,
        x.as_of_date_sort,
        x.xtd_name,
        x.xtd_name_sort,
        x.xtd_name_date,
        x.xtd_name_date_sort,
        x.basic_xtd,
        x.xtd_date_key,
        x.date_key,

        -- ty dates
        y.min_xtd_date_key,
        y.max_xtd_date_key,
        y.min_prev_xtd_date_key,
        y.max_prev_xtd_date_key,

        -- swap in the shifted dates as the generic ly dates
        x.ly_shft_date_key as ly_date_key,
        y.min_ly_shft_xtd_date_key as min_ly_xtd_date_key,
        y.max_ly_shft_xtd_date_key as max_ly_xtd_date_key,
        y.min_ly_prev_shft_xtd_date_key as min_ly_prev_xtd_date_key,
        y.max_ly_prev_shft_xtd_date_key as max_ly_prev_xtd_date_key,

        -- unshifted dates, as reference for now
        x.ly_date_key as ly_date_key_uns,
        y.min_ly_xtd_date_key as min_ly_xtd_date_key_uns,
        y.max_ly_xtd_date_key as max_ly_xtd_date_key_uns,
        y.min_ly_prev_xtd_date_key as min_ly_prev_xtd_date_key_uns,
        y.max_ly_prev_xtd_date_key as max_ly_prev_xtd_date_key_uns,

        -- shifted dates, as reference for now
        x.ly_shft_date_key,
        y.min_ly_shft_xtd_date_key,
        y.max_ly_shft_xtd_date_key,
        y.min_ly_prev_shft_xtd_date_key,
        y.max_ly_prev_shft_xtd_date_key

    from xtds_with_ly x

    inner join xtds_with_min_max y

    on x.as_of_date = y.as_of_date
    and x.as_of_date_text = y.as_of_date_text
    and x.xtd_name_date = y.xtd_name_date

),

max_day_per_week as (

    -- get the max date key of each week
    
    select 
        fisc_year_week,
        max(date_key) as max_date_key

    from dates

    group by fisc_year_week
),


days_of_week_with_saturday as (

    -- now add that saturday to all the day records for that week (so we can sum up daily data into saturday's date)
    select 
        dates.fisc_year_week,
        dates.date_key, 
        max_day_per_week.max_date_key
    
    from dates
    
    inner join max_day_per_week
    on dates.fisc_year_week = max_day_per_week.fisc_year_week

),

min_day_per_week as (

    -- get the min date key of each week

    select 
        fisc_year_week,
        week_counter,
        min(date_key) as min_date_key

    from dates

    group by fisc_year_week,week_counter

),

days_of_week_with_next_sunday as (

    -- now add the next sunday to each week (so we can sum up daily data into sunday's date)
    select 
        dates.fisc_year_week,
        dates.date_key, 
        min_day_per_week.min_date_key as min_next_week_date_key
    
    from dates
    inner join min_day_per_week
    on dates.week_counter + 1 = min_day_per_week.week_counter
),

tomorrow as (

    -- add tomorrows date to each day
    select 
        d1.date_key, 
        d2.date_key as date_key_next_day
    
    from dates d1
    inner join dates d2
    on d1.date_counter + 1 = d2.date_counter
),


final as (

    -- now put it all together

    select

        a.type,
        a.as_of_date,
        a.as_of_date_text,
        a.as_of_date_sort,
        a.xtd_name,
        a.xtd_name_sort,
        a.xtd_name_date,
        a.xtd_name_date_sort,
        a.basic_xtd,
        a.xtd_date_key,
        a.date_key,

        -- ty dates
        a.min_xtd_date_key,
        a.max_xtd_date_key,
        a.min_prev_xtd_date_key,
        a.max_prev_xtd_date_key,

        -- the shifted dates are used in the generic ly dates
        a.ly_date_key,
        a.min_ly_xtd_date_key,
        a.max_ly_xtd_date_key,
        a.min_ly_prev_xtd_date_key,
        a.max_ly_prev_xtd_date_key,

        -- unshifted dates are included as reference as needed
        a.ly_date_key_uns,
        a.min_ly_xtd_date_key_uns,

        -- here are the additional measures from ctes above
        b.max_date_key as min_ly_xtd_date_uns_eow,
        c.min_next_week_date_key as min_ly_xtd_date_uns_next_sun,
        d.date_key_next_day as max_ly_xtd_date_key_uns_next_day,
        
        a.max_ly_xtd_date_key_uns,
        a.min_ly_prev_xtd_date_key_uns,
        a.max_ly_prev_xtd_date_key_uns,

        -- shifted dates as reference for now
        a.ly_shft_date_key,
        a.min_ly_shft_xtd_date_key,
        a.max_ly_shft_xtd_date_key,
        a.min_ly_prev_shft_xtd_date_key,
        a.max_ly_prev_shft_xtd_date_key

    from xtd_ly_min_max_join a


    -- get the last day of the week for a given date
    left outer join days_of_week_with_saturday b
    on a.min_ly_xtd_date_key_uns = b.date_key


    -- get the first day of the next week for a given date
    left outer join days_of_week_with_next_sunday c
    on a.min_ly_xtd_date_key_uns = c.date_key


    -- get tomorrow for a given date
    left outer join tomorrow d
    on a.max_ly_xtd_date_key_uns = d.date_key

)

select * from final