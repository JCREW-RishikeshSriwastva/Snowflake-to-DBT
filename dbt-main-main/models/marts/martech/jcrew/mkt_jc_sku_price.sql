{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
jc_sku_price AS (
    SELECT *
    FROM {{ ref('int_mif__jc_sku_price') }}
)

SELECT * FROM jc_sku_price