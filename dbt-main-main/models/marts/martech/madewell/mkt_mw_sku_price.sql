{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
mw_sku_price AS (
    SELECT *
    FROM {{ ref('int_mif__mw_us_price') }}
)

SELECT * FROM mw_sku_price