{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH
mkt_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_mw_product_base_en') }}
),

mkt_product_upcoming_base_en AS (
    SELECT *, null as consumer_notice, null as long_description_fit, null as long_description_tech
    FROM {{ ref('mkt_mw_product_upcoming_base_en') }}
),

mkt_combined AS (
    SELECT *, 'mkt_mw_product_base_en' AS _source
    FROM mkt_product_base_en
    UNION ALL
    SELECT *, 'mkt_mw_product_upcoming_base_en' AS _source
    FROM mkt_product_upcoming_base_en
    WHERE ID NOT IN (SELECT ID FROM mkt_product_base_en)
),

int_style_color_images AS (
    SELECT
        STYLE_COLOR,
        SHOTS AS SHOT_TYPES
    FROM {{ ref('int_akamai_mif__mw_style_color_images') }}
),

mkt_stylitics_product_base AS (
    SELECT
        base.ID,
        base.TITLE,
        base.SFCC_DESCRIPTION_2 AS DESCRIPTION,
        base.LINK,
        base.SFCC_MOBILE_LINK AS MOBILE_LINK,
        base.PRICE,
        base.SALE_PRICE,
        base.SFCC_GOOGLE_PRODUCT_CATEGORY AS GOOGLE_PRODUCT_CATEGORY,
        base.BRAND,
        base.CONDITION,
        base.IMAGE_LINK,
        base.ADDITIONAL_IMAGE_LINK,
        base.SWATCH_IMAGE_LINK,
        base.PRODUCT_TYPE,
        base.SIZE,
        base.AVAILABILITY,
        base.AVAILABILITY_DATE,
        base.MPN_2 AS MPN,
        base.GTIN,
        base.MPN AS PRD_ID,
        base.ITEM_GROUP_ID,
        base.GENDER,
        base.AGE_GROUP,
        COALESCE(base.COLOR,base.COLOR_NAME) AS COLOR,
        base.ADWORDS_REDIRECT,
        base.IMAGE_LINK_EXT,
        base.SIZE_TYPE,
        base.DEFAULT_COLOR_CODE,
        base.IS_FINAL_SALE,
        COALESCE(base.SELLABLE_OH_US::varchar, '') AS AVAILABLE_INVENTORY,
        base.ONLINE_FROM,
        base.FAMILY_ID
    FROM mkt_combined base
    LEFT JOIN int_style_color_images img ON base.ITEM_GROUP_ID || '_' || base.COLOR_CD = img.STYLE_COLOR
)

SELECT * FROM mkt_stylitics_product_base
