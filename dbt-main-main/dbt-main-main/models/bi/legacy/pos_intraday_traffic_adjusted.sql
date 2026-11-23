{{
  config(
    materialized = "view"
  )
}}

-- this creates a view on the t_pos_intraday table that adjusts the traffic
-- based on the legacy table TRAFFIC_OVERRIDE_CONFIG
-- this is in the bi\legacy folder until we remove the legacy table


with dates as (

    select calendar_date, date_key
    
    from {{ ref('ref_date') }}

),


pos_data as (

    select * from {{ ref('pos_intraday') }} 
),


-- this legacy table contains the traffic adjustment configurations
-- we will move to sharepoint in the future

traffic_override as (
    
    select * from {{ source('src_data__edwprd', 'traffic_override_config') }}  
),


-- first get all the pos_intraday data, clearing out traffic for stores in the config table

pos_intraday_clear_out as (

select
    cast(pos.store_number as text) as store_number,
    pos.calendar_day,
    pos.calendar_day_est,
    pos.sale_type,
    pos.number_of_transactions,
    pos.units,
    pos.sale_hour,
    pos.sale_hour_est,
    pos.net_amount,
    case when traffic_override.plant = pos.store_number then 0 else pos.traffic_in end as traffic_in,    --clear out traffic where needed
    case when traffic_override.plant = pos.store_number then 0 else pos.traffic_out end as traffic_out,  --clear out traffic where needed
    pos.new_transactions,
    pos.retail_cost,
    pos.calendar_day_smushed,
    pos.sale_hour_smushed,
    pos.updated_at

from pos_data pos

-- get the date keys
left outer join dates
on pos.calendar_day = dates.calendar_date

-- check the traffic override table (join on both store and date)
left outer join traffic_override
on pos.store_number = traffic_override.plant
and dates.date_key between traffic_override.start_date_key and traffic_override.end_date_key

),


-- next add traffic only records, for the store needing adjustment, using the source store's traffic records
-- clear out the non traffic measures

pos_intraday_traffic_adj as (

select
    cast(traffic_override.plant as text) as store_number,
    pos.calendar_day,
    pos.calendar_day_est,
    pos.sale_type,
    0 as number_of_transactions,
    0 as units,
    pos.sale_hour,
    pos.sale_hour_est,
    0 as net_amount,
    pos.traffic_in,
    pos.traffic_out,
    0 as new_transactions,
    0 as retail_cost,
    pos.calendar_day_smushed,
    pos.sale_hour_smushed,
    pos.updated_at

from pos_data pos

-- get the date keys
left outer join dates
on pos.calendar_day = dates.calendar_date

-- check the traffic override table (join on both store and date)
inner join traffic_override
on pos.store_number = traffic_override.substitute_plant
and dates.date_key between traffic_override.start_date_key and traffic_override.end_date_key

-- traffic records only
WHERE pos.traffic_out != 0

),

final as (

    select * from pos_intraday_clear_out

    union all 

    select * from pos_intraday_traffic_adj

)

select * from final
