{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH
mkt_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE LINK NOT LIKE 'uat.madewell.com%'
    AND NVL(IMAGE_LINK,'')!=''
    AND ID NOT IN ('99101566093','99101776410') -- Excluded GCs
),

int_style_marketplace AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style_marketplace') }}
),

int_style_baazarvoice AS (
    SELECT *
    FROM {{ ref('int_mif__mw_bv_ratings') }}
),

int_sku_inventory AS (
    SELECT *
    FROM {{ ref('int_mif__mw_sku_inv') }}
),

stg_akamai_s7 AS (
    SELECT *
    FROM {{ ref('stg_akamai__mw_shots') }}
),

int_sfcc_folder_style AS (
    SELECT STYLE
    FROM {{ ref('int_sfcc__mw_folder_style_production') }}
    WHERE FOLDER_ID like '%newarrivals%'
    GROUP BY STYLE
),

mkt_bluecore_product_base AS (
    SELECT
        ID AS SKU,
        SHORT_DESCRIPTION AS TITLE,
        SALE_PRICE AS SALE,
        GENDER,
        PRODUCT_TYPE AS CAT,
        inv.SELLABLE_OH_US AS INVENTORY,
        ITEM_GROUP_ID AS STYLE,
        LINK,
        SFCC_DESCRIPTION AS DESC,
        CASE
            WHEN NVL(s7.NAME,'')!='' THEN REGEXP_REPLACE(IMAGE_LINK, '/[^/]*$', '/') || s7.NAME || REGEXP_SUBSTR(IMAGE_LINK, '\\?.*')
            ELSE IMAGE_LINK
        END AS IMGLINK,
        'Madewell' AS MADEWELL,
        PRODUCT_TYPE AS CATEGORY,
        CASE
            WHEN PRICE!=SALE_PRICE AND CONTAINS(SALE_PRICE,'.99') THEN 'Y'
            ELSE 'N'
        END AS ON_SALE,
        CASE
            WHEN PRICE!=SALE_PRICE AND NOT CONTAINS(SALE_PRICE,'.99') THEN 'Y'
            ELSE 'N'
        END AS IS_PROMO,
        CASE
            WHEN NVL(inv.IS_AVAILABLE,'')!='' THEN inv.IS_AVAILABLE
            ELSE 'N'
        END AS IS_AVAILABLE,
        CASE 
            WHEN NVL(inv.IS_BACKORDERED,'')!='' THEN inv.IS_BACKORDERED
            ELSE 'N'
        END AS IS_BACKORDER,
        ROUND(bv.AVERAGE_USER_RATING,2) AS BV_RATING,
        bv.TOTAL_REVIEWS AS BV_COUNT,
        TO_CHAR (inv.INIT_INVENTORY_RCV_DATE, 'mm/dd/yyyy') AS DEBUT_DATE,
        CASE 
            WHEN NVL(marketplace.IS_MARKETPLACE,'')!='' THEN marketplace.IS_MARKETPLACE
            ELSE 'N'
        END AS IS_MARKETPLACE,
        CASE
            WHEN NVL(folder.STYLE,'')!='' THEN 'Y'
            ELSE 'N'
        END AS IS_NEW_ARRIVALS, 
        base.LINK_COLOR_CODE AS COLOR_CODE,
        BASE_TITLE,
        base.SIZE,
        base.COLOR
    FROM mkt_product_base_en base
    LEFT JOIN int_sku_inventory inv on base.ID=inv.SKU
    LEFT JOIN int_style_baazarvoice bv on base.ITEM_GROUP_ID=bv.STYLE
    LEFT JOIN int_style_marketplace marketplace on base.ITEM_GROUP_ID=marketplace.STYLE
    LEFT JOIN stg_akamai_s7 s7 on s7.NAME=base.LINK_STYLE||'_'||base.LINK_COLOR_CODE||'_ld'
    LEFT JOIN int_sfcc_folder_style folder on base.ITEM_GROUP_ID=folder.STYLE
)

SELECT * FROM mkt_bluecore_product_base