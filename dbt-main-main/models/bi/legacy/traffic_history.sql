{{
  config(
    materialized = "view",
    persist_docs = {"columns": true}
  )
}}

-- this view generates the historical traffic count and trans count data for intraday models
-- this legacy view uses EDWPRD.XFRM.T_POS_INTRADAY_OVRD as this is temporary
-- this view will ultimately be retired and replaced in Phase 2, after Shoppertrack and new T_SALES models are in place

with

dates as (

    select 
        calendar_date, 
        date_key,
        date_text,
        ly_shft_date_key
    
    from {{ ref('ref_date') }}

),

store_tbl as (
    
    select 
        store_number, 
        time_zone,
        snowflake_timezone
    
    from {{ ref('store') }} 
    
),


historical_traffic as (

    select 
        
        traffic.*,
        store_tbl.store_number as store_id,
        store_tbl.store_number,
        store_tbl.time_zone,

        -- set the calday to a date type column
        to_date(to_char(calday),'YYYYMMDD') as calendar_day,

       -- set lkp sales hour for datetime local timestamp
        case when rt_salhour = 24 
             then 0 
             else try_to_number(rt_salhour)
        end as lkp_sale_hour_lcl,

        -- generate new est columns based on local columns
        to_timestamp(to_varchar(calendar_day) || ' ' || to_varchar(lpad(lkp_sale_hour_lcl,2,'0') || ':00:00')) as datetime_local,       
        CONVERT_TIMEZONE(COALESCE(snowflake_timezone, 'America/New_York'), 'America/New_York', datetime_local) AS datetime_est,
        to_date(datetime_est) as calendar_day_est,
        hour(datetime_est) as sale_hour_est,
        
        -- handle current intraday sales hour nuances for EST sales hour
        
        -- missing timezones that are staying local times in the report
        case when store_tbl.time_zone in ('HAW','MSTNO') then rt_salhour 
             else sale_hour_est
        end as sale_hour_temp,

        case when store_tbl.time_zone in ('HAW','MSTNO') 
             then calendar_day
             else calendar_day_est
        end as calendar_day_temp,


        -- force all est hours to be included in the current date
        case when calendar_day_temp != calendar_day or rt_salhour = 24
             then 23
             else sale_hour_temp
        end as rpt_sale_hour_est,
  
  
        -- set reporting local hour
        case when rt_salhour = 24 
             then null 
             else lkp_sale_hour_lcl
        end as rpt_sale_hour_lcl

    
    -- from traffic adjusted legacy POS data
    from {{ source('src_data__edwprd', 't_pos_intraday_ovrd') }}  traffic
    

    -- get store master (for time zone check)
    left outer join store_tbl
    on traffic.plant = store_tbl.store_number

    -- only for LY date for today
    where calday = (select date_text from dates 
                    where date_key = (select ly_shft_date_key from dates 
                                      where calendar_date = to_date(convert_timezone('America/New_York',current_timestamp))))


),


comp_flags as 
(

    select 
        store_number,
        date_day,
        is_ty_comp_ind,
        is_ly_comp_ind
        
    from {{ ref('int_comp_ind_shifted') }} 

    -- only for LY date for today
    where date_day = (select calendar_date from dates 
                      where date_key = (select ly_shft_date_key from dates 
                                        where calendar_date = to_date(convert_timezone('America/New_York',current_timestamp))))
),


final as (

    SELECT

        try_to_number(to_varchar(historical_traffic.calendar_day, 'YYYYMMDD')) as "Date Key",
        historical_traffic.rpt_sale_hour_est * 3600 AS "Time Key",
        historical_traffic.rpt_sale_hour_lcl * 3600 as "Local Time Key",
        historical_traffic.store_id as "Location Key",

        'Act/Trend' AS "Version",

        historical_traffic.calendar_day AS "Date",
        historical_traffic.store_number AS "Store Number",
        historical_traffic.rpt_sale_hour_lcl AS "Hour",
        historical_traffic.time_zone AS "Time Zone",

        -- convert to letters to align with PBI
        case when comp_flags.is_ty_comp_ind = true then 'C' else 'N' end AS "TY Comp Ind",
        case when comp_flags.is_ly_comp_ind = true then 'C' else 'N' end AS "LY Comp Ind",

        -- measures

        SUM(historical_traffic.rpa_tcmatr) AS TRANS_COUNT,
        SUM(historical_traffic.ztra_pos) AS TRAFFIC_COUNT

        -- adjusted historial traffic
        FROM historical_traffic 
          
        -- get comp flags
        left outer join comp_flags
        ON historical_traffic.store_id = comp_flags.store_number
        AND historical_traffic.calendar_day = comp_flags.date_day

        group by all
       
     
)

select * from final