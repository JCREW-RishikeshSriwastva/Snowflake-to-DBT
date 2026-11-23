{{
  config(
    materialized = "view",
    persist_docs = {"columns": true}
  )
}}


with

store_tbl as (
    
    select 
        store_number, 
        time_zone,
        snowflake_timezone
    
    from {{ ref('store') }} 
    
),


intraday_sales as (

    select 
        sales.*,

        to_varchar(sales.store_number) as store_id,
        store_tbl.time_zone,

        -- undo 00 to 24 logic found in the rt_salehour
        cast(case when sale_hour = 24 
             then 0 
             else sale_hour
             end as number(38,0)) as lkp_sale_hour_lcl,
  
        -- generate new est columns based on local columns
        to_timestamp(to_varchar(calendar_day) || ' ' || to_varchar(lpad(to_varchar(lkp_sale_hour_lcl),2,'0') || ':00:00')) as revised_datetime_local,
        convert_timezone(coalesce(snowflake_timezone, 'America/New_York'), 'America/New_York', revised_datetime_local) AS revised_datetime_est,
        to_date(revised_datetime_est) as revised_calendar_day_est,
        hour(revised_datetime_est) as revised_sale_hour_est,
        
        -- handle current intraday sales hour nuances
        
        -- missing timezones that are staying local times in the report
        case when store_tbl.time_zone in ('HAW','MSTNO') then sale_hour 
             else revised_sale_hour_est
        end as sale_hour_temp,

        case when store_tbl.time_zone in ('HAW','MSTNO') 
             then calendar_day
             else revised_calendar_day_est
        end as calendar_day_temp,


        -- force all est hours to be included in the current date
        case when calendar_day_temp != calendar_day or sale_hour = 24
             then 23
             else sale_hour_temp
        end as rpt_sale_hour_est,
  
  
        -- set reporting local hour
        case when sale_hour = 24 
             then null 
             else lkp_sale_hour_lcl
        end as rpt_sale_hour_lcl

    
    -- this is the traffic adjusted version of the pos_intraday data
    from {{ ref('pos_intraday_traffic_adjusted') }} as sales

    -- get store master (for time zone check)
    left outer join store_tbl
    on to_varchar(sales.store_number) = store_tbl.store_number

    -- only for today
    where calendar_day = {{ get_today_est() }}
    


),


comp_flags as 
(

    select 
        store_number,
        date_day,
        is_ty_comp_ind,
        is_ly_comp_ind
        
    from {{ ref('int_comp_ind_shifted') }} 

    -- only for today
    where date_day = {{ get_today_est() }}
    
),


final as (

    select
        try_to_number(to_varchar(intraday_sales.calendar_day, 'YYYYMMDD')) as "Date Key",
        intraday_sales.rpt_sale_hour_est * 3600 AS "Time Key",
        intraday_sales.rpt_sale_hour_lcl * 3600 as "Local Time Key",
        intraday_sales.store_id as "Location Key",

        'Act/Trend' AS "Version",

        intraday_sales.calendar_day AS "Date",
        intraday_sales.store_number AS "Store Number",
        intraday_sales.rpt_sale_hour_lcl AS "Hour",
        intraday_sales.time_zone AS "Time Zone",

        -- convert to letters as we need to support C, N, S for week 53 years in general
        case when comp_flags.is_ty_comp_ind = true then 'C' else 'N' end AS "TY Comp Ind",


        -- measures

        intraday_sales.units AS NET_U,
        intraday_sales.net_amount AS NET_R,
        intraday_sales.retail_cost AS NET_C,
        intraday_sales.number_of_transactions AS TRANS_COUNT,
        intraday_sales.traffic_out AS TRAFFIC_COUNT


        -- get todays hourly sales (and last years)
        from intraday_sales 
          
        -- get comp flags
        left outer join comp_flags
        on intraday_sales.store_id = comp_flags.store_number
        and intraday_sales.calendar_day = comp_flags.date_day
       
     
)

select * from final