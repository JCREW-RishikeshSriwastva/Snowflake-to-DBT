{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH mkt_jc_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_jc_product_base_en') }}
    WHERE AVAILABILITY!='out of stock'
),

int_jc_lily_attributes AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_lily_attributes') }}
),

int_jc_sku_plan AS (
    SELECT DISTINCT EAN_UPC
    FROM {{ ref('int_cpr__jc_sku_plan') }}
),

int_jc_mirakl AS (
    SELECT STYLE
    FROM {{ ref('int_cpr__jc_mirakl_sku') }}
),

int_jc_category_id AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_category_id') }}
),

stg_jc_allowed_countries AS (
    SELECT STYLE
    FROM {{ ref('stg_sfcc__jc_allowed_countries') }}
    WHERE (COUNTRY_LIST='ALL' OR COUNTRY_LIST LIKE '%CA%')
),

int_bv_ratings as (
    SELECT STYLE AS BV_STYLE,
            round(AVERAGE_USER_RATING, 2) as AVERAGE_USER_RATING,
            TOTAL_REVIEWS
    FROM {{ ref('int_mif__jc_bv_ratings')}}
),

shots_base AS (
    SELECT
        SKU,
        REGEXP_SUBSTR(
            REGEXP_SUBSTR(
                REGEXP_SUBSTR(
                    SPLIT_PART(COALESCE(TRIM(IMAGE_LINK), ''), '?', 1),
                    's7-img-facade/(.+)$', 1, 1, 'i', 1
                ),
                '[^/]+$', 1, 1
            ),
            '^[A-Za-z0-9]{5}_[A-Za-z0-9]{6}_(.+)$', 1, 1, 'ie', 1
        ) AS shot
    FROM mkt_jc_product_base_en
    UNION ALL
    SELECT
        base.SKU,
        REGEXP_SUBSTR(
            REGEXP_SUBSTR(
                REGEXP_SUBSTR(
                    SPLIT_PART(TRIM(f.value::varchar), '?', 1),
                    's7-img-facade/(.+)$', 1, 1, 'i', 1
                ),
                '[^/]+$', 1, 1
            ),
            '^[A-Za-z0-9]{5}_[A-Za-z0-9]{6}_(.+)$', 1, 1, 'ie', 1
        ) AS shot
    FROM mkt_jc_product_base_en base,
        TABLE(FLATTEN(INPUT => SPLIT(COALESCE(base.IMAGE_LINK_EXT, ''), ','))) f
    WHERE TRIM(f.value::varchar) != ''
),

shots_agg AS (
    SELECT
        SKU AS SHOTS_SKU,
        LISTAGG(DISTINCT shot, ',') WITHIN GROUP (ORDER BY shot) AS SHOTS
    FROM shots_base
    WHERE shot IS NOT NULL
    GROUP BY SKU
),

mkt_pmg_jc_product_base_ca AS (
    SELECT 
        SKU AS ID,
        TITLE,
        DESC AS DESCRIPTION,
        GOOGLE_PRODUCT_CATEGORY AS G_GOOGLE_PRODUCT_CATEGORY,
        PRODUCT_TYPE AS G_PRODUCT_TYPE,
        CA_LINK AS LINK,
        REPLACE(IMAGE_LINK,'crop1254','pdp_fs418_3x_zoom') AS IMAGE_LINK,
        CONDITION,
        CA_PRICE AS PRICE,
        CA_SALE AS SALE_PRICE,
        BRAND AS G_BRAND,
        MPN AS G_MPN,
        ITEM_GROUP_ID AS G_ITEM_GROUP_ID,
        CASE
                WHEN GENDER='unisex' AND CATEGORY_ID like '%girl%' THEN 'female'
                WHEN GENDER='unisex' AND CATEGORY_ID like '%boy%' THEN 'male'
                ELSE GENDER
        END AS G_GENDER,
        AGE_GROUP AS G_AGE_GROUP,
        COLOR AS G_COLOR,
        SIZE AS G_SIZE,
        AVAILABILITY AS G_AVAILABILITY,
        COG,
        ADWORDS_REDIRECT AS G_ADWORDS_REDIRECT,
        REPLACE(IMAGE_LINK_EXT,'crop1254','pdp_fs418_3x_zoom') AS IMAGE_LINK_EXT,
        SIZE_TYPE AS G_SIZE_TYPE,
        AVAILABILITY_DATE AS G_AVAILABILITY_DATE,
        VARIANT,
        CUSTOM_LABEL AS CUSTOM_LABEL_0,
        RELEASE_DATE,
        IS_PROMO,
        IS_MARKDOWN,
        lily.MATERIAL AS G_MATERIAL,
        lily.PATTERN AS G_PATTERN,
        CASE
            WHEN sku_plan.EAN_UPC IS NOT NULL THEN 'yes'
            ELSE 'no'
        END AS CURRENT_SEASON,
        NVL(cat.CATEGORY_ID,'') AS CATEGORYHEADER,
        COLOR_FAMILY_DESC AS PRIMARY_COLOR,
        NVL(LONG_DESCRIPTION,'') AS LONG_DESC,
        NVL(LONG_DESCRIPTION_FIT,'') AS LONG_FIT,
        NVL(LONG_DESCRIPTION_TECH,'') AS LONG_TECH,
        CASE
            WHEN NVL(mirakl.STYLE,'')!='' THEN 'yes'
            ELSE 'no'
        END AS IS_MARKETPLACE,
        AVERAGE_USER_RATING,
        TOTAL_REVIEWS,
        shots_agg.SHOTS,
        base.GTIN AS GTIN,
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
        lily.NECK_STYLE AS LILY_NECK_STYLE,
        lily.OCCASION AS LILY_OCCASION,
        lily.RISE AS LILY_RISE,
        lily.SLEEVE_LENGTH AS LILY_SLEEVE_LENGTH,
        lily.SLEEVE_STYLE AS LILY_SLEEVE_STYLE,
        lily.STRAP_DETAIL AS LILY_STRAP_DETAIL,
        lily.STRETCH AS LILY_STRETCH,
        lily.STYLE AS LILY_STYLE
    FROM mkt_jc_product_base_en base
    LEFT JOIN int_jc_lily_attributes lily ON base.SKU=lily.EAN_UPC
    LEFT JOIN int_jc_sku_plan sku_plan ON base.SKU=sku_plan.EAN_UPC
    LEFT JOIN int_jc_mirakl mirakl ON base.ITEM_GROUP_ID=mirakl.STYLE
    LEFT JOIN int_jc_category_id cat ON base.ITEM_GROUP_ID=cat.PRODUCT_ID
    INNER JOIN stg_jc_allowed_countries allowed_style on base.ITEM_GROUP_ID=allowed_style.STYLE
    LEFT JOIN int_bv_ratings bv ON base.ITEM_GROUP_ID=bv.BV_STYLE
    LEFT JOIN shots_agg ON base.SKU = shots_agg.SHOTS_SKU
)

SELECT * FROM mkt_pmg_jc_product_base_ca