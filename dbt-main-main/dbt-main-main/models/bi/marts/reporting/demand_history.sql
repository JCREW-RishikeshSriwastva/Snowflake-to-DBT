{{
  config(
    materialized = "view"
  )
}}


with date_range as (
    
    select * from {{ ref('int_datetime_get_tyly_range_up_to_yesterday') }} 
    
),


historical_demand as 
(
    select dmd.*,
        
        to_date(calday,'YYYYMMDD') as calendar_date,
        
        CASE dmd.ZC_CMPBR
            WHEN '01' THEN 'I0'
            WHEN '02' THEN 'I4'
            ELSE 'I6'
        END as distribution_channel_id,

    from {{ source('edw', 't_demand') }} dmd

    inner join date_range
    on date_range.date_text = dmd.calday

    -- only certain record types
    WHERE dmd.ZTYPE_CD = 'ORD' 
    AND dmd.ZPSH_STCD NOT IN ('Q','P','N','J') 
    AND SUBSTRING(dmd.ZPRD_PCD,1,5) NOT IN ('99999','00999','99101') 

    -- for direct channels only
    AND (dmd.distr_chan in ('I0','M1','I4','M4','I6','M6') OR PLANT IS NOT NULL)

    -- skip blank product brand
    AND ZC_CMPBR IS NOT NULL
),


final as (

    SELECT

        -- join keys
        try_to_number(historical_demand.calday) as "Date Key",
        CAST(SUBSTR(historical_demand.TIME,1,2) * 3600 AS NUMBER(38,0)) AS "Time Key",
        CAST(SUBSTR(historical_demand.TIME,1,2) * 3600 AS NUMBER(38,0)) as "Local Time Key",
        historical_demand.distribution_channel_id as "Location Key",

        'Act' AS "Version",
    
        -- these are just for reference, not used in PBI joins
        historical_demand.calendar_date AS "Date",
        historical_demand.distribution_channel_id AS "Distribution Channel ID",
        SUBSTR(historical_demand.TIME,1,2) AS "Hour",

        -- measures
        COUNT(DISTINCT ZORH_ID) AS DMD_ORD,
        SUM("ZDEM_QTY") AS DMD_U,
        SUM("ZDEM_RTL") AS DMD_R,
        SUM("ZDEM_COST") AS DMD_C 

    FROM historical_demand

    GROUP BY ALL

) 

select * from final