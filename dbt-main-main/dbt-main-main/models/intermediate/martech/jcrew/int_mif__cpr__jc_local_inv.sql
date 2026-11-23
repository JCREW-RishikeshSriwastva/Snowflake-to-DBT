{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH stg_mif_jc_store_data AS (
    SELECT *
    FROM {{ ref('stg_mif__jc_store_data') }}
),

stg_mif_jc_blue_in_str_inv AS (
    SELECT *
    FROM {{ ref('stg_mif__jc_blue_in_str_inv') }}
),

stg_cpr_jc_sku AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_sku') }}
),

stg_mif_jc_sku_publish_price AS (
    SELECT *
    FROM {{ ref('stg_mif__jc_sku_publish_price') }}
),

stg_mif_jc_web_inventory AS (
    SELECT *
    FROM {{ ref('stg_mif__jc_product_inventory') }}
),

int_jc_local_inv AS (
    SELECT 
        case
            when c.TYPE = 'J.Crew' then 'J'
            when c.TYPE = 'J.Crew Factory' then 'F'
        end BRAND, 
        a.store_nbr as STORE_ID,
        Trim(US_SALE_PRICE) AS PRICE,
        'USD' AS CURRENCY,
        c.COUNTRY COUNTRY_CODE,
        e.GTIN ITEM_UPC_GTIN,       
        b.SKU SKU,
        1 QUANTITY_FLAG
    FROM stg_mif_jc_blue_in_str_inv a,
         stg_mif_jc_web_inventory b,
         stg_mif_jc_store_data c,
         stg_mif_jc_sku_publish_price d,
         stg_cpr_jc_sku e
    WHERE a.true_oh > 2   
     AND b.variant = a.sku
     AND c.site_id = a.store_nbr
     AND b.sku=d.sku
     AND b.sku=e.sku
     AND c.active = 1
     AND UPPER(c.country)='US'
     AND c.TYPE in ('J.Crew','J.Crew Factory')     
    ORDER BY a.store_nbr
)

SELECT * FROM int_jc_local_inv