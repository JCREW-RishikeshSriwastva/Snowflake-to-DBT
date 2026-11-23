{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH 
stg_mirakl_sku AS (
    SELECT 
        *
    FROM 
        {{ ref('stg_mif__mw_mirakl_sku') }}
),

stg_sku AS (
    SELECT 
        *
    FROM
        {{ ref('stg_mif__mw_sku') }}
),

mw_sku_marketplace AS (
    SELECT
        DISTINCT skus.STYLE,
        CASE
            WHEN TRANSLATE(brand, chr(10)||chr(11)||chr(13), ' ') IS NOT NULL THEN 'Y'
            ELSE 'N'
        END IS_MARKETPLACE      
    FROM 
        stg_sku skus
        left join stg_mirakl_sku mirakl on skus.STYLE=mirakl.variant_group_code
)

SELECT * FROM mw_sku_marketplace