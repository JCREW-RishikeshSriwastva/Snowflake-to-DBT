{{
  config(
    materialized = "incremental",
    incremental_strategy = "merge",
    unique_key = 'location_key'
  )
}}


-- this is a key dimension table for reporting
-- leaving this as incremental, though it is small, to ensure no records get accidentally deleted due to upstream



with str_recs as 
(
    select * from {{ref('int_prep_locations')}} 
),


extra_recs as 
(
    select * from {{ref('int_build_extra_locations')}} 
),


final as 
(
    select * from str_recs

    UNION ALL     

    select * from extra_recs

)

Select * from final

