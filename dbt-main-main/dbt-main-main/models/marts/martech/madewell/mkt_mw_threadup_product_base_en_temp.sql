{{
    config(
        materialized='table'
    )
}}

WITH
mkt_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE NVL(IMAGE_LINK,'')!=''
),

mw_style_color_images AS (
    SELECT
        STYLE_COLOR,
        CASE
            WHEN NVL(ONFIG,'')!='' AND NVL(SHOTS,'')!='' THEN '_m,' || SHOTS
            WHEN NVL(ONFIG,'')='' AND NVL(SHOTS,'')!='' THEN SHOTS
        END AS SHOTS
    FROM {{ ref('int_akamai_mif__mw_style_color_images') }}
),

mw_style_color_images_ld AS (
    SELECT
        STYLE_COLOR,
        'https://www.madewell.com/images/' || STYLE_COLOR || '_ld' || '?hei=1280' AS IMAGE_LD
    FROM {{ ref('int_akamai_mif__mw_style_color_images') }}
    WHERE SHOTS LIKE '%_ld%'
),

mkt_threadup_product_base AS (
    SELECT
        ITEM_GROUP_ID AS MANUFACTURER_PRODUCT_NUMBER,
        TITLE AS PRODUCT_TITLE,
        COLOR,
        COLOR_CD,
        IMAGE_LD AS IMAGE_LINK_LD,     
        ARRAY_TO_STRING(
            TRANSFORM(
            FILTER(
                SPLIT(NVL(SHOTS,''), ','),
                x -> TRIM(x::string) <> ''
            ), x -> 'https://www.madewell.com/images/'|| img.STYLE_COLOR || TRIM(x::string) || '?hei=1280'),
            ','                                               
        ) AS ORIGINAL_IMAGE_LINK,
        SFCC_DESCRIPTION_2 AS ADDITIONAL_ATTRIBUTES,
        DESCRIPTION,
        LINK AS ORIGINAL_PRODUCT_LINK,
        SALE_PRICE AS MSRP,
        SWATCH_IMAGE_LINK AS COLOR_SWATCH_LINK,
        PRODUCT_TYPE AS CATEGORY,
        SIZE,
        GENDER
    FROM mkt_product_base_en base
    LEFT JOIN mw_style_color_images img ON base.ITEM_GROUP_ID || '_' || base.COLOR_CD = img.STYLE_COLOR
    LEFT JOIN mw_style_color_images_ld ld ON base.ITEM_GROUP_ID || '_' || base.COLOR_CD = ld.STYLE_COLOR
    WHERE base.TITLE is not null
)

SELECT * FROM mkt_threadup_product_base