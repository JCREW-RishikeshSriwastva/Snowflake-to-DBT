{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH
fa_product_base_en AS (
    SELECT *,
        SUBSTRING(IMAGE_LINK,LENGTH('https://factory.jcrew.com/s7-img-facade/')+1,12) AS BASE_STYLE_COLOR
    FROM {{ ref('mkt_fa_product_base_en') }}
    WHERE NVL(IMAGE_LINK,'')!=''
),

int_jc_bv_reviews AS (
    SELECT *
    FROM {{ ref('int_mif__jc_bv_ratings') }}
),

int_fa_style_color_images AS (
    SELECT *
    FROM {{ ref('int_cpr__akamai__jc_style_color') }}
),

fa_zembula_product_base AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        SKU,
        REGEXP_REPLACE(TITLE,'"','\\\\"') AS TITLE,
        SALE AS SALE_PRICE,
        PRICE AS FULL_PRICE,
        'USD' AS CURRENCY,
        IMAGE_LINK AS IMAGE_URL,
        LINK AS PDP_URL,
        OH AS INV,
        AVERAGE_USER_RATING AS RATING,
        CASE
            WHEN NVL(ONFIGS,'')!='' THEN REPLACE(ONFIGS,BASE_STYLE_COLOR,'') 
            ELSE NULL
        END AS SHOTS
    FROM fa_product_base_en base
    LEFT JOIN int_fa_style_color_images img on base.BASE_STYLE_COLOR=img.STYLE_COLOR
    LEFT JOIN int_jc_bv_reviews bv on base.ITEM_GROUP_ID=bv.STYLE
)

SELECT * FROM fa_zembula_product_base