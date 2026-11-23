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

date_range as (
    
    select * from {{ ref('int_datetime_get_tyly_range_up_to_yesterday') }} 
    
),


historical_sales as (

    select 
        
        sales.*,
        store_tbl.time_zone,
        
        -- set the calday to a date type column
        to_date(to_char(calday),'YYYYMMDD') as calendar_day,

       -- undo 00 to 24 logic found in the rt_salehour
        case when rt_salhour = 24 
             then 0 
             else try_to_number(rt_salhour)
        end as rpt_sale_hour_lcl,

        -- generate new est columns based on local columns
        to_timestamp(to_varchar(calendar_day) || ' ' || to_varchar(lpad(rpt_sale_hour_lcl,2,'0') || ':00:00')) as datetime_local,
        {{ convert_from_ntz_by_timezone(timestamp_col='datetime_local') }} AS datetime_est,
        to_date(datetime_est) as calendar_day_est,
        hour(datetime_est) as sale_hour_est,


        -- now handle current intraday sales hour nuances
        
        -- missing timezones that are staying local times in the report
        case when store_tbl.time_zone in ('HAW','MSTNO') 
             then rpt_sale_hour_lcl
             else sale_hour_est
        end as sale_hour_temp,

        case when store_tbl.time_zone in ('HAW','MSTNO') 
             then calendar_day
             else calendar_day_est
        end as calendar_day_temp,


        -- force all est hours to be included in the current date
        -- and skip '00' for est (as legacy code currently does)
        case when calendar_day_temp != calendar_day
             then 23
             when rt_salhour = '00' 
             then -1
             else sale_hour_temp
        end as rpt_sale_hour_est
        

    from {{ source('edw','t_sales') }} sales
    
    inner join date_range
    on date_range.date_text = sales.calday

    -- get store master (for time zone check)
    left outer join store_tbl
    on sales.plant = store_tbl.store_number

    -- only get the retail channels (hardcoded for now)
    where distr_chan IN ('R3','F4','R6')

),


comp_flags as 
(
    select 
        store_number,
        date_day,
        is_ty_comp_ind,
        is_ly_comp_ind
        
    from {{ ref('int_comp_ind_shifted') }} 

    inner join date_range
    on date_range.calendar_date = date_day
    
),


final as (

    SELECT

        try_to_number(historical_sales.calday) as "Date Key",
        CAST(historical_sales.rpt_sale_hour_est * 3600 AS NUMBER(38,0)) AS "Time Key",
        CAST(historical_sales.rpt_sale_hour_lcl * 3600 AS NUMBER(38,0)) as "Local Time Key",
        historical_sales.plant as "Location Key",

        'Act' AS "Version",

        historical_sales.calendar_day AS "Date",
        historical_sales.plant AS "Store Number",
        historical_sales.rpt_sale_hour_lcl AS "Hour",
        historical_sales.time_zone AS "Time Zone",

        -- convert to letters as we need to support C, N, S for week 53 years in general
        case when comp_flags.is_ty_comp_ind = true then 'C' else 'N' end AS "TY Comp Ind",
        case when comp_flags.is_ly_comp_ind = true then 'C' else 'N' end AS "LY Comp Ind",

        -- measures

        COUNT(distinct historical_sales.rpa_tnr) AS TRANS_COUNT,

        SUM(historical_sales.rpa_rlq) AS NET_U,
        SUM(historical_sales.rpa_sat) AS NET_R,
        SUM(historical_sales.rpa_cst) AS NET_C


    -- get todays hourly sales (and last years)
    FROM historical_sales 

    -- get comp flags
    left outer join comp_flags
    ON historical_sales.plant = comp_flags.store_number
    AND historical_sales.calendar_day = comp_flags.date_day

        
    -- do the groupby to get data to the store/hour level    
    GROUP BY ALL

)

select * from final
