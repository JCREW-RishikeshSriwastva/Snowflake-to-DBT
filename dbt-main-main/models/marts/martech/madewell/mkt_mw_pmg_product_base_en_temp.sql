{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
mkt_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE IS_IMAGE_SHOT_EXIST='Y' 
    AND NVL(IMAGE_LINK,'')!=''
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

int_style_marketplace AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style_marketplace') }}
),

int_lily_attributes AS (
    SELECT *
    FROM {{ ref('int_cpr__mw_lily_attributes') }}
),

mkt_pmg_product_base AS (
    SELECT
        ID AS SKU,
        TITLE,
        DESCRIPTION AS DESC,
        PRODUCT_TYPE AS TYPE,
        PRODUCT_TYPE AS TYPE2,
        LINK,
        IMAGE_LINK AS IMAGE,
        CONDITION,
        PRICE,
        SALE_PRICE,
        base.BRAND AS BRAND,
        MPN_2 AS MPN,
        ITEM_GROUP_ID AS STYLE,
        GENDER,
        AGE_GROUP,
        COLOR,
        SIZE,
        AVAILABILITY,
        COST,
        ADWORDS_REDIRECT AS ADWORDS_URL,
        IMAGE_LINK_EXT AS IMAGE_EXT,
        SIZE_TYPE,
        AVAILABILITY_DATE,
        base.GTIN_SKU AS GTIN,
        CUSTOM_LABEL AS CUSTOM,
        SHOTS,
        CASE
            WHEN IS_MARKETPLACE='Y' THEN 'yes'
            ELSE 'no'
        END AS IS_MARKETPLACE,
        DEFAULT_COLOR_CODE,
        IS_FINAL_SALE,
        ONLINE_FROM,
        FAMILY_ID,
        round(BV_RATING, 2) AS AVERAGE_USER_RATING,
        BV_COUNT AS TOTAL_REVIEWS,
        GET_PATH(TRY_PARSE_JSON(base.consumer_notice), 'consumer_notice_type')::varchar AS CONSUMER_NOTICE,
        lily.BACK_STYLE AS LILY_BACK_STYLE,
        lily.COLOR_FAMILY AS LILY_COLOR_FAMILY,
        lily.COVERAGE AS LILY_COVERAGE,
        lily.DENIM_COLOR AS LILY_DENIM_COLOR,
        lily.DENIM_WASH AS LILY_DENIM_WASH,
        lily.DETAILS AS LILY_DETAILS,
        lily.EMBELLISHMENTS AS LILY_EMBELLISHMENTS,
        lily.FABRIC_CONTENT AS LILY_FABRIC_CONTENT,
        lily.FABRIC_QUALITY AS LILY_FABRIC_QUALITY,
        lily.FIT AS LILY_FIT,
        lily.HEEL_HEIGHT AS LILY_HEEL_HEIGHT,
        lily.LENGTH AS LILY_LENGTH,
        lily.MATERIAL AS LILY_MATERIAL,
        lily.NECK_STYLE AS LILY_NECK_STYLE,
        lily.OCCASION AS LILY_OCCASION,
        lily.PATTERN_PRINTS AS LILY_PATTERNS_PRINT,
        lily.RISE AS LILY_RISE,
        lily.SLEEVE_lENGTH AS LILY_SLEEVE_LENGTH,
        lily.SLEEVE_STYLE AS LILY_SLEEVE_STYLE,
        lily.STRAP_DETAIL AS LILY_STRAP_DETAIL,
        lily.STRETCH AS LILY_STRETCH,
        lily.STYLE AS LILY_STYLE
    FROM mkt_product_base_en base
    LEFT JOIN int_style_marketplace marketplace ON base.ITEM_GROUP_ID=marketplace.STYLE
    LEFT JOIN mw_style_color_images img ON base.ITEM_GROUP_ID || '_' || base.COLOR_CD = img.STYLE_COLOR
    LEFT JOIN int_lily_attributes lily ON base.ID = lily.EAN_UPC
)

SELECT * FROM mkt_pmg_product_base