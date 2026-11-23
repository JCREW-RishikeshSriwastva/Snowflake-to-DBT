{{
  config(
    materialized = "view"
  )
}}

-- this view uses the lkp comp ind snapshot to find all the store/dates that have had recent changes in their flags
--   this will be used to assist in determining what fact records need to reloaded into RPT tables (demand,sales, etc)
--   and what partitions will need to be refreshed in any PBI table that has multiple partitions
--       need to set a field using the 15th of the given month for the PBI partition process

-- this only really necessary if the comp ind is materialized onto an rpt table and/or a table is multi partitioned in PBI
--   created so it is available as needed

-- this model takes four passes at the snapshot table looking for 1 comp flag at a time on the table
--   as we need to know which flag changed, to know what records/partitions to reload/process
--   for now, only TY and LY comp inds are active, as the LLY,3LY,4LY flags are not being used yet in dbt




with comp_ss as (

    -- Find all the snapshot records with recent changes 
    -- current set as last two days, so we can handle if daily process is skipped for a day (we may need to widen this)
    -- assumes that a dbt_valid_from column indicates that a totally new record was added 
    --     or an update was made for a given store/date on the snapshot

    select * from {{ ref('snapshot__lkp_comp_ind') }} 

    where dbt_valid_from >= to_date(convert_timezone('America/New_York',current_timestamp)) - 2


),

comp_date_shift as (

    -- get the date shifting view, so we can shift dates as needed
    -- as comp inds are set based on 364 days back, meaning they are shifted, so need the shifted dates

    select
        date_key,
        calendar_date,
        date_ny,
        date_nny,
        date_nnny,
        date_nnnny

    from {{ ref('int_comp_ind_shift_years') }} 
),


locations as (

    -- this will support expanding any changes for warehouses, that have > 1 location id
    -- warehouses have multiple records, one per channel they belong to (eg I0, M1)
    -- as we need the location id on this table for downstream needs

    select 
        store_num as store_number, 
        location_id,
        distr_chnl_id as distribution_channel_id

    from {{ ref('dim_location') }}
),


ty_partitions as (

    -- TY Store/Dates Changed (only need the distinct store/dates)
    -- this will get all store/dates where there is a change in any of the ty comp inds (ty, ty_lly, ty_llly, ty_lllly)

    select distinct
        store_number,
        date_key,
        calendar_date,
        to_date(year(calendar_date) || '-' || month(calendar_date) || '-' || 15) as partition_range_start,
        'TY' as mode

    from comp_ss

),


ly_partitions as (

    -- and then getting the LY date for the TY date of the change, using the comp shifted view

    select distinct
        comp_ss.store_number,
        comp_date_shift.date_key,
        comp_date_shift.calendar_date,
        to_date(year(comp_date_shift.calendar_date) || '-' || month(comp_date_shift.calendar_date) || '-' || 15) as partition_range_start,
        'LY' as mode

    from comp_ss

    inner join comp_date_shift
    on comp_ss.calendar_date = comp_date_shift.date_ny

),


-- note: the remaining sections support the additional flags (that we had for 2019, but can be used in the future)
-- these will need to revisted and the logic above reworked to get these flags to flow properly
-- this is because we will need to inspect what exact columns actually changes in the snapshot

/*lly_changes as (

    -- LLY Store/Dates Changed

    select 
        store_number,
        date_key,
        calendar_date,
        min(ty_comp_ind_lly) as min_ty_comp_ind_lly,
        max(ty_comp_ind_lly) as max_ty_comp_ind_lly

    from comp_ss 

    group by all

    having min_ty_comp_ind_lly <> max_ty_comp_ind_lly

),

lly_partitions as (

    select 
        store_number,
        comp_date_shift.date_key,
        comp_date_shift.calendar_date,
        to_date(year(comp_date_shift.calendar_date) || '-' || month(comp_date_shift.calendar_date) || '-' || 15) as partition_range_start,
        'LLY' as mode

    from lly_changes

    inner join comp_date_shift
    on lly_changes.calendar_date = date_nny


),


llly_changes as (

    -- LLLY Store/Dates Changed

    select 
        store_number,
        date_key,
        calendar_date,
        min(ty_comp_ind_llly) as min_ty_comp_ind_llly,
        max(ty_comp_ind_llly) as max_ty_comp_ind_llly

    from comp_ss 

    group by all

    having min_ty_comp_ind_llly <> max_ty_comp_ind_llly

),

llly_partitions as (

    select 
        store_number,
        comp_date_shift.date_key,
        comp_date_shift.calendar_date,
        to_date(year(comp_date_shift.calendar_date) || '-' || month(comp_date_shift.calendar_date) || '-' || 15) as partition_range_start,
        'LLLY' as mode

    from llly_changes

    inner join comp_date_shift
    on llly_changes.calendar_date = date_nnny


),


lllly_changes as (

    -- LLLLY Store/Dates Changed

    select 
        store_number,
        date_key,
        calendar_date,
        min(ty_comp_ind_lllly) as min_ty_comp_ind_lllly,
        max(ty_comp_ind_lllly) as max_ty_comp_ind_lllly

    from comp_ss 

    group by all

    having min_ty_comp_ind_lllly <> max_ty_comp_ind_lllly

),

lllly_partitions as (

    select 
        store_number,
        comp_date_shift.date_key,
        comp_date_shift.calendar_date,
        to_date(year(comp_date_shift.calendar_date) || '-' || month(comp_date_shift.calendar_date) || '-' || 15) as partition_range_start,
        'LLLLY' as mode

    from lllly_changes

    inner join comp_date_shift
    on lllly_changes.calendar_date = date_nnnny

*/


all_partitions as (

    select * from ty_partitions

    union all

    select * from ly_partitions

    /*union all

    select * from lly_partitions

    union all

    select * from llly_partitions

    union all

    select * from lllly_partitions*/

),



final as (

    select 
    locations.location_id,
    locations.distribution_channel_id,
    all_partitions.store_number,
    all_partitions.date_key,
    all_partitions.calendar_date,
    all_partitions.partition_range_start,
    all_partitions.mode

    from all_partitions

    -- this will expand for the DCs that are in two channels as needed
    left outer join locations
    on all_partitions.store_number = locations.store_number

    -- dont look out into the future, as there are no facts that are in the future
    where calendar_date < to_date(CONVERT_TIMEZONE('America/New_York',current_timestamp)) + 2

) 


select * from final