{{
  config(
    materialized = "table"
  )
}}


-- this model creates one row per location/date with all comp flags on one row (ty, ly, lly, llly,lllly)
-- this allows for easy joining to facts by location/date to access/use all the comp inds to make comp measures
-- there are the normal ty and ly comp inds used most often

-- there are also flags to compare to lly thru lllly, which were used historical to compare to 2019 (last pre covid year)
--   to use these special flags in the future years, the source files will need to be updated with additional rows
--   this code will be commented out for now.  If it is deemed we need to get these older flags into the dbt models
--   we will uncomment and work through an inbound process

-- there is an issue with the Week 53 comp flag.  It used to be C in edw.t_store_comp but now its blank, for example store 508.  
--   this is really just week 53 as a TY vs week 01 as a LY (in the shifted calendar)
--   Is this in error or now expected going forward? (Week 53 is non comp in both shifted and unshifted calendars)
--   MPA had these as comp back in 2023, Store Ops wanted them all non comp.  So guessing that hpyerion has them non-comp, and that has flowed
--      into t_store_comp now
--   Do we still need the C vs S logic then?  Should we keep it, as it will handle this in the future years?
--   What about the Direct Warehouses?  They are still coming through as comp, as they are always comp



with store_comp_tbl as (

    -- this is the source for the current comp flags (ty)
    -- the boolean is changed to the 'C' for comp, as this model's comp ind can have more than 2 values

    select 
        store_number as store_number,
        date_day as calendar_date,
        case when is_comp_flag = 1 then 'C' else '' end as comp_ind

    from {{ ref('store_comp') }} 

    where store_number is not null
    and calendar_date is not null

),


comp_date_shift as (

    -- this view provides all the date references to get ly thur lllly dates, including shifted calendars, for a given date

    select  
        calendar_date,
        date_ny,
        date_nny,
        date_nnny,
        date_nnnny

    from {{ ref('int_comp_ind_shift_years') }} 

),

-- the next 3 CTEs are getting the special flags, found on various tables (need to club/create sources)
-- they were for comparing with 2019, the last pre covid year
-- but can be reused in the future if compare ty to other years (lly,llly,lllly) is required

/*
comp_21_19_flags as (

    -- this is the offline 2021 vs 2019 comp flags from the second comp ind field stored in the t_store_comp table
    -- dont think is actively being loaded into dbt in that flow
    -- may need to copy off those flags into a separate static INBOUIND file
    -- may combine this with the next two manual files, to create one consolidated offline comp flag file to manage/load

    select
        coalesce(zcmp_plnt,'NULL') as store_number,
        to_date(calday,'YYYYMMDD') as calendar_date,
        coalesce(zcompslcd,'') as comp_ind

    from edw.analytics.t_store_comp

    where calday between '20210131' and '20220129'

    and store_number is not null
    and calendar_date is not null
),


comp_22_19_flags as (

    -- this is the offline 2022 vs 2019 comp flags

    select 
        coalesce(zcmp_plnt,'NULL') as store_number,
        to_date(calday,'YYYYMMDD') as calendar_date,
        coalesce(zcomps_cd,'') as comp_ind

    from edwdev.xfrm.lkp_comp_ind_2022_stg

    where store_number is not null
    and calendar_date is not null
),


comp_23_19_flags as (

    -- this is the offline 2023 vs 2019 comp flags

    select 
        coalesce(zcmp_plnt,'NULL') as store_number,
        to_date(calday,'YYYYMMDD') as calendar_date,
        coalesce(zcomps_cd,'') as comp_ind

    from edwdev.xfrm.lkp_comp_ind_2023_stg

    where store_number is not null
    and calendar_date is not null
),
*/

dates as (

    -- this is the date table with all the columns for trasforming dates for bi

    select
        calendar_date, 
        date_key, 
        fisc_year_num, 
        fisc_week_num,
        shift_mode,
        date_text

    from {{ ref('ref_date') }}  
),



shift_enabled_store_comp as (

    -- join the ty comp ind data with date year shift view, to get date references for ly etc

    select 
        store_comp_tbl.store_number,
        store_comp_tbl.calendar_date,
        store_comp_tbl.comp_ind,
        date_ny, 
        date_nny,
        date_nnny,
        date_nnnny

    from store_comp_tbl

    inner join comp_date_shift
    on store_comp_tbl.calendar_date = comp_date_shift.calendar_date



),


final as (

    -- this final table includes a pk for the downstream snapshot
    -- and a comp_id as a composite key for PBI (as a replacement to an integer key)
    -- the comp ind value is also determined, support special shifting logic
    -- coalesces included just in case the joins return nulls values (no record found in left join)

    select

        -- create a pk (to support snapshotting)
        {{ dbt_utils.generate_surrogate_key(['ty.store_number','ty.calendar_date']) }} AS pk,

        -- natural key
        ty.store_number || '|' || coalesce(dates.date_text,'NULL') as comp_id,

        ty.store_number,
        dates.date_key,
        ty.calendar_date,

        --  a. stick the original boolean ty comp ind/ly comp ind from store_comp here for daily comparison process  

        ty.comp_ind as ty_comp_ind_orig,
        coalesce(ly.comp_ind,'') as ly_comp_ind_orig,


        -- b. here are the special shifting ty and ly comp inds, due to 53 weeks years
        --    it enables the ability to shift and unshift comp sales for years when LY year has 53 weeks
        --    and when the TY has 53 weeks
        --    C = comp
        --    S = shifted/special comp (it is only used when comparing week 53 to week 01 of a 53 week year)
        --        this may not be needed in the future
        --        can be revisited when hit 2028

        case when ty.comp_ind = 'C' 
              and dates.fisc_week_num = 53 
              and dates.fisc_year_num >= 2023
            then 'S'
            else ty.comp_ind
        end as ty_comp_ind_s,

        case when coalesce(ly.comp_ind,'') = 'C' 
              and dates.fisc_week_num = 1 
              and dates.shift_mode = 'TY' 
              and dates.fisc_year_num >= 2023
            then 'S'
            else coalesce(ly.comp_ind,'')
        end as ly_comp_ind_s,


        -- c. here are the comp inds for stores datasets (using the base measure names); currently using same logic as EDM MPA 
        --    though we may need to change this in 2028

        case when ty.comp_ind = 'C' 
                    and dates.fisc_week_num = 53 
                    and dates.fisc_year_num >= 2023 
            then 'S'
            else ty.comp_ind
        end as ty_comp_ind,

        case when coalesce(ly.comp_ind,'') = 'C' 
                    and dates.fisc_week_num = 1 
                    and dates.shift_mode = 'TY' 
                    and dates.fisc_year_num >= 2023
            then 'S'
            else coalesce(ly.comp_ind,'')
        end as ly_comp_ind,


        -- d. here are the remaining inds (2ly,3ly,4ly) - include coalesce in case join returns nulls
        -- this section currently commented out and the fields set to blank, until we determine we need to reinstate

        /*
        coalesce(tylly.comp_ind,'') as ty_comp_ind_lly,
        coalesce(lly.comp_ind,'') as lly_comp_ind,

        coalesce(tyllly.comp_ind,'') as ty_comp_ind_llly,
        coalesce(llly.comp_ind,'') llly_comp_ind,

        coalesce(tylllly.comp_ind,'')  as ty_comp_ind_lllly,
        coalesce(lllly.comp_ind,'') as lllly_comp_ind,
        */

        -- blanking this out for now, until deemed necessary
        '' as ty_comp_ind_lly,
        '' as lly_comp_ind,

        '' as ty_comp_ind_llly,
        '' llly_comp_ind,

        ''  as ty_comp_ind_lllly,
        '' as lllly_comp_ind,


        -- e. provide the timestamp for these records
        current_timestamp as created_at


    -- the shift enabled ty comp ind table
    from shift_enabled_store_comp ty

    -- get the comp ind for ny to make the ly comp_ind
    left outer join store_comp_tbl ly
    on ty.date_ny = ly.calendar_date
    and ty.store_number = ly.store_number

    -- commenting out these joins, as not currently needed.  will reinstate when needed

    -- get the comp ind for 2021-2019 to make the ty_comp_ind_lly
    --left outer join comp_21_19_flags tylly
    --on ty.calendar_date = tylly.calendar_date
    --and ty.store_number = tylly.store_number

    -- get the comp ind for nny to make the lly comp_ind
    --left outer join comp_21_19_flags lly
    --on ty.date_nny = lly.calendar_date
    --and ty.store_number = lly.store_number

    -- get the comp ind for 2022-2019 to make the ty_comp_ind_llly
    --left outer join comp_22_19_flags tyllly
    --on ty.calendar_date = tyllly.calendar_date
    --and ty.store_number = tyllly.store_number

    -- get the comp ind for nnny to make the llly comp_ind
    --left outer join comp_22_19_flags llly
    --on ty.date_nnny = llly.calendar_date
    --and ty.store_number = llly.store_number

    -- get the comp ind for 2023-2019 to make the ty_comp_ind_llly
    --left outer join comp_23_19_flags tylllly
    --on ty.calendar_date = tylllly.calendar_date
    --and ty.store_number = tylllly.store_number

    -- get the comp ind for nnnny to make the lllly comp_ind
    --left outer join comp_23_19_flags lllly
    --on ty.date_nnnny = lllly.calendar_date
    --and ty.store_number = lllly.store_number

    -- get date info
    inner join dates
    on ty.calendar_date = dates.calendar_date

)

select * from final