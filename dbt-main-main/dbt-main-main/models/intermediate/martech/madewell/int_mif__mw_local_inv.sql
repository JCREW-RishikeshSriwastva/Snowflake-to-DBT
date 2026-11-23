{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH stg_mif_mw_blue_in_str_inv AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_blue_in_str_inv') }}
),

stg_mif_mw_sku AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_sku') }}
),

stg_mif_mw_store_data AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_store_data') }}
),

stg_mif_mw_web_inv AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_web_inv') }}
),

stg_mif_mw_publish_price AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_publish_price') }}
),

int_mw_local_inv AS (
    SELECT
        'M' AS BRAND, 
        a.store_nbr as STORE_ID,
        Trim(SALE_PRICE) AS PRICE,
        'USD' AS CURRENCY,
        c.COUNTRY COUNTRY_CODE,
        e.GTIN ITEM_UPC_GTIN,       
        b.SKU SKU,
        1 QUANTITY_FLAG
    FROM stg_mif_mw_blue_in_str_inv a,
         stg_mif_mw_web_inv b,
         stg_mif_mw_store_data c,
         stg_mif_mw_publish_price d,
         stg_mif_mw_sku e
   WHERE a.true_oh > 2                
     AND b.variant = a.sku
     AND c.site_id = a.store_nbr
     AND b.sku=d.ean_upc
     AND b.sku=e.ean_upc
     AND c.active = 1
     AND UPPER(c.country)='US'
     AND c.TYPE = 'Madewell'
    ORDER BY a.store_nbr
)

SELECT * FROM int_mw_local_inv