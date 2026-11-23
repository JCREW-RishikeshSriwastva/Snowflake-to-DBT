{{
  config(
    materialized = "view"
  )
}}

-- this view gets all the reference dates, per date, to assist in comp ind calculations (ly, lly, llly ,lllly comp inds)
-- its does a bunch of self joins on the dim date table to get these reference dates/attributes
-- the view finds the next years' dates, to be used to find ly dates downstream
-- this handles both unshifted and shifted scenarios, across the four years of potential comparisons


with dates as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num, 
        fisc_day_num,
        ly_shft_date_key,
        lly_shft_date_key

        from {{ ref('ref_date') }}

    -- only for years that we actually have historical data
    where fisc_year_num >= 2017
),

ny_date as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num, 
        fisc_year_num - 1 as fisc_year_num_match, 
        fisc_day_num 

    from dates
),

nny_date as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num, 
        fisc_year_num - 2 as fisc_year_num_match, 
        fisc_day_num 

    from dates
),

nnny_date as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num, 
        fisc_year_num - 3 as fisc_year_num_match, 
        fisc_day_num 

    from dates
),

nnnny_date as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num, 
        fisc_year_num - 4 as fisc_year_num_match, 
        fisc_day_num 

    from dates
),

ny_date_shift as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num,
        fisc_day_num,
        ly_shft_date_key 

    from dates
),

nny_date_shift as (

    select 
        calendar_date, 
        date_key, 
        fisc_year_num,
        fisc_day_num,
        lly_shft_date_key 

    from dates
),




final as (

    select 

        dates.calendar_date, 

        -- assume 2017 as ly comp and lly comp data is shifting
        --ny_date_shift.calendar_date as date_ny,
        --nny_date_shift.calendar_date as date_nny,

        -- not shifting 2017 as ly comp and lly comp data, until someone confirms they were shifted
        case when dates.fisc_year_num = 2017 then ny_date.calendar_date else ny_date_shift.calendar_date end as date_ny,
        case when dates.fisc_year_num = 2017 then nny_date.calendar_date else nny_date_shift.calendar_date end as date_nny,

        nnny_date.calendar_date as date_nnny,
        nnnny_date.calendar_date as date_nnnny,
        ny_date_shift.calendar_date as date_ny_s,
        nny_date_shift.calendar_date as date_nny_s,

        dates.date_key,

        -- assume 2017 as ly comp and lly comp data is shifting
        --ny_date_shift.date_key as date_key_ny,
        --nny_date_shift.date_key as date_key_nny,

        -- not shifting 2017 as ly comp and lly comp data, until someone confirms they were shifted
        case when dates.fisc_year_num = 2017 then ny_date.date_key else ny_date_shift.date_key end as date_key_ny,
        case when dates.fisc_year_num = 2017 then nny_date.date_key else nny_date_shift.date_key end as date_key_nny,

        nnny_date.date_key as date_key_nnny,
        nnnny_date.date_key as date_key_nnnny,
        ny_date_shift.date_key as date_key_ny_s,
        nny_date_shift.date_key as date_key_nny_s,

        dates.fisc_day_num, 
        ny_date_shift.fisc_day_num as fisc_day_num_ny_s,
        ny_date_shift.fisc_year_num as ny_s,
        nny_date_shift.fisc_day_num as fisc_day_num_nny_s,
        nny_date_shift.fisc_year_num as nny_s,

        dates.fisc_year_num as ty, 
        ny_date.fisc_year_num as ny, 
        nny_date.fisc_year_num as nny, 
        nnny_date.fisc_year_num as nnny, 
        nnnny_date.fisc_year_num as nnnny


    from dates

    -- bring back date attributes of where this date is the ly date of another date, (as the other date is the ny of the given date)
    left outer join ny_date
    on dates.fisc_day_num = ny_date.fisc_day_num
    and dates.fisc_year_num = ny_date.fisc_year_num_match

    -- nny
    left outer join nny_date
    on dates.fisc_day_num = nny_date.fisc_day_num
    and dates.fisc_year_num = nny_date.fisc_year_num_match

    -- nnny
    left outer join nnny_date
    on dates.fisc_day_num = nnny_date.fisc_day_num
    and dates.fisc_year_num = nnny_date.fisc_year_num_match

    -- nnnny
    left outer join nnnny_date
    on dates.fisc_day_num = nnnny_date.fisc_day_num
    and dates.fisc_year_num = nnnny_date.fisc_year_num_match


    -- bring back date attributes of where this date is the shift ly date of another date, (as the other date is the ny of the given date)
    left outer join ny_date_shift
    on dates.date_key = ny_date_shift.ly_shft_date_key

    -- bring back date attributes of where this date is the shift lly date of another date, (as the other date is the ny of the given date)
    left outer join nny_date_shift
    on dates.date_key = nny_date_shift.lly_shft_date_key


)

select * from final