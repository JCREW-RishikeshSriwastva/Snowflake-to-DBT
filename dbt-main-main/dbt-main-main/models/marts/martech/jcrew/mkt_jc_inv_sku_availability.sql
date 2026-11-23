{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH int_sku_inventory AS (
    SELECT *
    FROM {{ ref('int_cpr__mif__jc_sku_inv') }}
),

mw_inv_info AS (
    SELECT
        SKU AS ID,
        US_AVAILABILITY AS AVAILABILITY
    FROM int_sku_inventory inv
)

SELECT * FROM mw_inv_info