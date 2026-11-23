{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH int_sku_price AS (
    SELECT
        p.SKU,
        p.US_LIST_PRICE,
        CASE 
            WHEN ROUND(100 - ((CAST(p.US_SALE_PRICE AS NUMBER(28,2)) * 100) / CAST(p.US_LIST_PRICE AS NUMBER(28,2)))) >= 90 OR CAST(p.US_SALE_PRICE AS NUMBER(28,2)) = 0.00 THEN p.US_LIST_PRICE
            ELSE p.US_SALE_PRICE
        END AS US_SALE_PRICE,
        --p.US_SALE_PRICE,
        p.CA_LIST_PRICE,
        CASE 
            WHEN ROUND(100 - ((CAST(p.US_SALE_PRICE AS NUMBER(28,2)) * 100) / CAST(p.US_LIST_PRICE AS NUMBER(28,2)))) >= 90 OR CAST(p.US_SALE_PRICE AS NUMBER(28,2)) = 0.00 THEN p.CA_LIST_PRICE
            ELSE p.CA_SALE_PRICE
        END AS CA_SALE_PRICE,
        --p.CA_SALE_PRICE,
        jsp.COST
    FROM {{ ref('stg_mif__jc_sku_publish_price') }} p
    LEFT JOIN {{ref('stg_mif__jc_sku_price')}} jsp 
    ON p.SKU=jsp.EAN_UPC
    WHERE NVL(p.US_LIST_PRICE,0)>0 AND NVL(p.US_SALE_PRICE,0)>0
)

SELECT * FROM int_sku_price