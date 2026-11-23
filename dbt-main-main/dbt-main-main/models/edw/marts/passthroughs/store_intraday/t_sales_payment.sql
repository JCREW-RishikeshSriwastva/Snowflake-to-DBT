{{
  config(
    materialized = "view"
  )
}}
SELECT 
    {{dbt_utils.star(from=ref('stg_edw__t_sales_payment'))}}
FROM {{ref('stg_edw__t_sales_payment')}}