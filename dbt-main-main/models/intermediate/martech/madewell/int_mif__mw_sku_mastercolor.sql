{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH 
int_mif_mw_sku_mastercolor AS (
    SELECT
        EAN_UPC as SKU,
        UPPER(COLOR_FAMILY_DESC) as MASTER_COLOR,
        COLOR_CD
    FROM {{ ref('stg_mif__mw_sku') }}
)

SELECT * from int_mif_mw_sku_mastercolor