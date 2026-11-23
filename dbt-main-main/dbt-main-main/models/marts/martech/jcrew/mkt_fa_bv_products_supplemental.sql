{{
    config(
        materialized='table'
    )
}}

WITH mart_src_cte as (
    SELECT 
        PRODUCT_XML
    FROM {{ ref('int_fa_bv_products_supplemental') }}
)

SELECT *
FROM mart_src_cte