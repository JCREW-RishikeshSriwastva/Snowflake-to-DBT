{{
  config(
    materialized = "view"
  )
}}
SELECT 
    {{dbt_utils.star(from=ref('stg_edw__t_dayforce'))}}
FROM {{ref('stg_edw__t_dayforce')}}