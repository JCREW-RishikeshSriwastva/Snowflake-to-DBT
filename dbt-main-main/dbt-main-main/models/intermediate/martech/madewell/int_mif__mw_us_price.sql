{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
mw_sku_price AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_sku_price') }}
    WHERE UPPER(EAN_UPC)!='EAN_UPC'
),

stg_mw_us_price AS (
    SELECT 
       EAN_UPC as SKU,
       VARIANT,
       LEFT(VARIANT,5) AS STYLE,
       LIST_PRICE,
       --CURR_PRICE,
       CASE 
        WHEN ROUND(100 - ((CURR_PRICE * 100) / LIST_PRICE)) >= 90 OR CURR_PRICE = 0.00 THEN LIST_PRICE
        ELSE CURR_PRICE
       END AS CURR_PRICE,
       COST
  FROM mw_sku_price
  WHERE NVL(LIST_PRICE,0)>0 AND NVL(CURR_PRICE,0)>0
)

SELECT * FROM stg_mw_us_price
