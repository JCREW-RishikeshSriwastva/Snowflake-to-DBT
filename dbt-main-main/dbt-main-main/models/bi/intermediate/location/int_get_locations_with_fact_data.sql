{{
  config(
    materialized = "ephemeral"
  )
}}


-- this gets all the location_ids that exist in the reporting fact tables
-- this will grow as more fact tables are added to the dbt bi environment, and we determine the location primiary key approach
-- always include channel and brand level records as there are various facts that are at that level
-- for Intraday, direct data is at the channel level


with locations as 
(
    select * from {{ref('dim_location')}} 
),

date_range as (
    
    select * from {{ ref('int_datetime_get_tyly_range_up_to_yesterday') }} 
    
),

pos_intraday_stores  as (

    select distinct to_varchar(store_number) as store_number 
    from {{ ref('pos_intraday') }}
),

sales_history_stores as (

    select distinct plant as store_number 
    from {{ source('edw','t_sales') }} sales
    inner join date_range
    on date_range.date_text = sales.calday
    where distr_chan IN ('R3','F4','R6')
),

traffic_history_stores as (

    select distinct plant as store_number 
    from {{ source('edw','t_traffic') }} sales
    inner join date_range
    on date_range.date_text = sales.calday
    where distr_chan IN ('R3','F4','R6')
),


final as (


    select distinct location_key
    from locations
    where rec_type in ('BRD','CHL')

    union

    select location_key
    from locations
    inner join pos_intraday_stores
    on locations.location_id = pos_intraday_stores.store_number

    union

    select location_key
    from locations
    inner join sales_history_stores
    on locations.location_id = sales_history_stores.store_number
    
    union

    select location_key
    from locations
    inner join traffic_history_stores
    on locations.location_id = traffic_history_stores.store_number
          
)


select * from final
