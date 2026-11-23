{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH
stg_sfcc_mw_product_stage AS (
    SELECT *
    FROM {{ ref('stg_sfcc__mw_product_stage') }}
    WHERE ID LIKE '99%' AND LENGTH(ID) = 11
),

int_style_baazarvoice AS (
    SELECT *
    FROM {{ ref('int_mif__mw_bv_ratings') }}
),

int_us_price AS (
    SELECT *
    FROM {{ ref('int_mif__mw_us_price') }}
),

int_product_inventory AS (
    SELECT *
    FROM {{ ref('int_mif__mw_sku_inv') }}
),

int_mw_sku_attributes AS (
    SELECT *
    FROM {{ ref('int_mif__mw_sku_attributes') }}
),

int_sfcc_mw_product_upcoming AS (
    SELECT
        ID,
        CASE 
            WHEN NVL(TRIM(TITLE),'')!='' THEN REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(TITLE,CHAR(13),' '),CHAR(10),' '), '\'\'', '\t'), '\'', ''), '\t', '\'')
            ELSE ''
        END AS TITLE,
        REPLACE(REPLACE(DESCRIPTION,CHAR(13),' '),CHAR(10),' ') AS DESCRIPTION,
        REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE({{html_entity_decode('DESCRIPTION')}},'<ul>',''),'</ul>',''),'<li>',''),'</li>',''),CHAR(13),' '),CHAR(10),' ') AS SFCC_DESCRIPTION,
        REPLACE(REPLACE(DESCRIPTION,CHAR(13),' '),CHAR(10),' ') AS SFCC_DESCRIPTION_2,
        REGEXP_REPLACE(LINK, '^\'|\'$', '') AS LINK,
        MOBILE_LINK,
        PRICE,
        SALE_PRICE,
        GOOGLE_PRODUCT_CATEGORY,
        REPLACE(BRAND, ' ', '') AS BRAND,
        CONDITION,
        IMAGE_LINK,
        ADDITIONAL_IMAGE_LINK,
        SWATCH_IMAGE_LINK,
        CASE 
            WHEN NVL(TRIM(PRODUCT_TYPE),'')!='' THEN REPLACE(REPLACE(REPLACE(PRODUCT_TYPE, '\'\'', '\t'), '\'', ''), '\t', '\'')
            ELSE ''
        END AS PRODUCT_TYPE,
        SIZE,
        AVAILABILITY,
        AVAILABILITY_DATE,
        MPN,
        GTIN,
        product.PRD_ID,
        sku.gtin_sku AS GTIN_SKU,
        ITEM_GROUP_ID,
        GENDER,
        AGE_GROUP,
        CASE 
            WHEN NVL(TRIM(COLOR),'')!='' THEN REPLACE(REPLACE(REPLACE(COLOR, '\'\'', '\t'), '\'', ''), '\t', '\'')
            ELSE ''
        END AS COLOR,
        ADWORDS_REDIRECT,
        IMAGE_LINK_EXT,
        SIZE_TYPE,
        DEFAULT_COLOR_CODE,
        IS_FINAL_SALE,
        AVAILABLE_INVENTORY,
        ONLINE_FROM,
        FAMILY_ID,
        IS_MIRAKL,
        WASH,
        product.STYLE,
        STRETCH,
        RISE,
        CURVY,
        bv.AVERAGE_USER_RATING,
        bv.TOTAL_REVIEWS,
        inv.US_AVAILABILITY,
        inv.SELLABLE_OH_US,
        inv.IS_BACKORDERED,
        sku.COLOR_CD,
        sku.COLOR_NAME,
        sku.COLOR_FAMILY_DESC,
        price.COST,
        price.LIST_PRICE,
        price.CURR_PRICE,
        SUBSTRING(IMAGE_LINK,LENGTH('https://www.madewell.com/images/') + 1,POSITION('?' IN image_link) - LENGTH('https://www.madewell.com/images/') - 1) AS SHOT_NAME,
        inv.SELLABLE_OO_QTY,
        inv.INIT_INVENTORY_RCV_DATE 
    FROM stg_sfcc_mw_product_stage product
    LEFT JOIN int_style_baazarvoice bv on product.ITEM_GROUP_ID=bv.STYLE
    LEFT JOIN int_us_price price on product.ID=price.SKU
    LEFT JOIN int_product_inventory inv on product.ID=inv.sku
    LEFT JOIN int_mw_sku_attributes sku on product.ID=sku.sku
)

SELECT * FROM int_sfcc_mw_product_upcoming
