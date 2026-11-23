{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- small reporting model to support Intraday reports
-- giving info to the date and hour being reported on


with date_tbl as 
(
    select * from {{ ref('dim_date_expanded') }}  

    where pbi_active = 'Y' 
    and expand_flag = 'N' 
),

latest_sales_hour as 
(
    SELECT 
    TOP 1 
    "Sales Hour",
    "Hour Sort"
    
    FROM {{ ref('hour') }}
    
    WHERE "Hour Sort" <= current_hour
    ORDER BY "Hour Sort" DESC

),

final as (


    SELECT
    'Today' AS "Date Name",
    date_tbl.calendar_date AS "Report Date",
    latest_sales_hour."Sales Hour" AS "Report Hour",
    date_tbl.date_key as "Date Key"

    FROM date_tbl

    CROSS JOIN latest_sales_hour

    WHERE date_tbl.calendar_date = {{ get_today_est() }}

)

select * from final