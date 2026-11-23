{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
stg_mif_sku AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_sku') }} 
),

int_mif_mw_sku_inv AS (
    SELECT
        STYLE,
        COUNT(DISTINCT SIZE_DESC) AS STYLE_COUNT
    FROM stg_mif_sku 
    GROUP BY STYLE
)

SELECT * FROM int_mif_mw_sku_inv