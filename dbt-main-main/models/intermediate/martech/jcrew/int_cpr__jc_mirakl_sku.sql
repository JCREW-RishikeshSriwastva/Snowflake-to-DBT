{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH 
stg_jc_mirakl_sku AS (
    SELECT 
        DISTINCT VARIANT_GROUP_CODE AS STYLE,
        TRANSLATE(BRAND, CHR(10) || CHR(11) || CHR(13), '') AS BRAND
    FROM {{ ref('stg_cpr__jc_mirakl_sku') }}
)

SELECT * FROM stg_jc_mirakl_sku