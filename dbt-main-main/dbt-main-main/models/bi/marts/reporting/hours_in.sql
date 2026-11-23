{{
  config(
    materialized = "view",
    persist_docs={"columns": true}
  )
}}

-- this model only includes hours that are considered actualized for today

with hour_tbl as 
(
    select * from {{ ref('hour') }}  
),

final as (

    select 
        "Sales Hour" AS "Hours In",
        "Hour Sort" AS "Hour Sort"

    from hour_tbl

    -- consider previous hour in, once 20 minutes past the hour
    where "Hour Sort" <=
    IFF(current_minute < 20,
    current_hour - 1,
    current_hour)

)

select * from final