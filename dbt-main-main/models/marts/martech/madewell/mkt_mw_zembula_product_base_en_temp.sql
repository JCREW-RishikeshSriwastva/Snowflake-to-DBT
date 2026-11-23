{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH
mw_product_base_en AS (
    SELECT *,
        SUBSTRING(IMAGE_LINK,LENGTH('https://www.madewell.com/images/')+1,12) AS BASE_STYLE_COLOR
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE NVL(IMAGE_LINK,'')!=''
    AND ID NOT IN ('99101566093','99101776410') -- Excluded GCs
),

int_mw_style_color_images AS (
    SELECT *
    FROM {{ ref('int_akamai_mif__mw_style_color_images') }}
),

mw_zembula_product_base AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        ID AS SKU,
        REGEXP_REPLACE(SHORT_DESCRIPTION,'"','\\\\"') AS TITLE,
        SALE_PRICE,
        PRICE AS FULL_PRICE,
        'USD' AS CURRENCY,
        IMAGE_LINK AS IMAGE_URL,
        LINK AS PDP_URL,
        SELLABLE_OH_US AS INV,
        ROUND(BV_RATING,2) AS RATING,
        SHOTS
    FROM mw_product_base_en base
    LEFT JOIN int_mw_style_color_images img on base.BASE_STYLE_COLOR=img.STYLE_COLOR
)

SELECT * FROM mw_zembula_product_base