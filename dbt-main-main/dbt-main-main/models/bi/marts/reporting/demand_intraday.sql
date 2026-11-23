{{
  config(
    materialized = "view",
    persist_docs = {"columns": true}
  )
}}

select 

-- create the join keys for PBI
try_to_number(to_varchar(order_date, 'YYYYMMDD')) as "Date Key",
order_hour * 3600 as "Time Key",
order_hour * 3600 as "Local Time Key",
distribution_channel_id as "Location Key",

'Act/Trend' as "Version",

order_date as "Date",
order_hour as "Hour",
distribution_channel_id as "Distribution Channel ID",

num_orders as DMD_ORD,
demand_qty as DMD_U,
demand_amount as DMD_R,
demand_cost as DMD_C,

-- show the timestamps, for pbi visibility
convert_timezone('America/New_York',last_synced_at) as "Last Synced",
convert_timezone('America/New_York',updated_at) as "Last Updated"


from {{ ref('mrt_demand_intraday') }}
