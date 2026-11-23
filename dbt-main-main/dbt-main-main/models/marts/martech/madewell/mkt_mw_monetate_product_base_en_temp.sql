{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH
mkt_product_base_en AS (
    SELECT
        *,
        REGEXP_REPLACE(TITLE,'"','&quot;') AS MODIFIED_TITLE,
        CASE
            WHEN LENGTH(SFCC_DESCRIPTION_2)<3 OR NVL(SFCC_DESCRIPTION_2,'')='' THEN MODIFIED_TITLE
            ELSE  SFCC_DESCRIPTION_2
        END AS SFCC_DESCRIPTION_MW,
        CASE
            WHEN REGEXP_LIKE(SFCC_DESCRIPTION_MW,'^<li>') THEN REPLACE(REPLACE(SFCC_DESCRIPTION_MW,'<li>',' '),'</li>',' ')
            ELSE REPLACE(REPLACE(REPLACE(REPLACE(SFCC_DESCRIPTION_MW,'<li>',''),'</li></ul>','</ul>'),'</li>''',''''),'</li>',' ')
            --ELSE REPLACE(REPLACE(REVERSE(REGEXP_REPLACE(REVERSE(REPLACE(SFCC_DESCRIPTION_MW, '</li>', '#PLACE-HOLDER#')), '#PLACE-HOLDER#','', 1)),'#PLACE-HOLDER#',' '),'<li>','')
        END AS MODIFIED_DESCRIPTION
    FROM {{ ref('mkt_mw_product_base_en') }}
),

mw_style_color_images AS (
    SELECT
        *,
        CASE
            WHEN NVL(EIEC,'')='' AND NVL(ONFIG,'')='' THEN 'Y'
            ELSE 'N'
        END AS MISSING_EIEC_ONFIG,
        CASE
            WHEN NVL(EIEC,'')!='' THEN 'Y'
            ELSE 'N'
        END AS HAS_EIEC,
    FROM {{ ref('int_akamai_mif__mw_style_color_images') }}
    UNION    
    -- Adding below code to enable gift cards
    SELECT * 
    FROM (
    VALUES
        ('999999510_','','','','2021-classic-giftcard','','2021-classic-giftcard','','N','Y'),
        ('999999522_','','','','2021-classic-giftcard','','2021-classic-giftcard','','N','Y')
    ) AS v(STYLE_COLOR, IS_EXT, IS_DEFAULT, BASE_COLOR, EIEC, SWATCH, ONFIG, SHOTS, MISSING_EIEC_ONFIG, HAS_EIEC)
),

mw_product_hierarchy AS (
    SELECT
        STYLE,
        CLASS_CD_M,
        CLASS_NAME,
        CAT_CD_M,
        CAT_NAME,
        LINE_CD_M
    FROM {{ ref('int_cpr__jc_product_hierarchy') }}
),

int_style_marketplace AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style_marketplace') }}
),

int_lily_attributes AS (
    SELECT *
    FROM {{ ref('int_cpr__mw_lily_attributes') }}
),

int_style_family_price_range AS (
    SELECT *
    FROM {{ ref('int_sfcc_mif__style_family_price_range') }}
),

-- Commented below block for reverting multiple categories, uncomment block post 2025 peak
int_style_folder_production As (
    SELECT 
        STYLE,
        CAT_ID
    FROM {{ ref('int_sfcc__mw_folder_style_production_grouped') }}
),

mkt_monetate_product_base AS (
    SELECT
        CASE
            WHEN ID in ('99101566093','99101776410') THEN ID
            ELSE ITEM_GROUP_ID || '_' || COLOR_CD 
        END AS ITEM_GROUP_ID,
        ITEM_GROUP_ID AS PARENT_PRODUCT_ID,
        BASE_STYLE AS SUPER_STYLE_ID,
        ID,
        CASE
            WHEN NVL(ONFIG,'')!='' AND NVL(cat.LINE_CD_M,'') IN ('MA2','PG2') THEN 'https://www.madewell.com/images/'|| img.ONFIG ||'?hei=1280'
            ELSE 'https://www.madewell.com/images/'|| img.EIEC ||'?hei=1280'
        END AS IMAGE_LINK,
        CASE
            WHEN NVL(PRODUCT_TYPE,'')='' THEN 'unisex'
            ELSE PRODUCT_TYPE
        END AS product_type,
        CASE
            WHEN NVL(img.EIEC,'')!='' THEN 'https://www.madewell.com/images/'|| img.EIEC ||'?hei=1280'
            ELSE ''
        END AS IMAGE_EIEC,
        CASE
            WHEN NVL(img.ONFIG,'')!='' THEN 'https://www.madewell.com/images/'|| img.ONFIG ||'?hei=1280'
            ELSE ''
        END AS IMAGE_ONFIG,
        CASE
            WHEN NVL(img.SHOTS,'')!='' AND SPLIT(img.SHOTS,',')[0]!='' THEN 'https://www.madewell.com/images/'|| BASE_COLOR || SPLIT(img.SHOTS,',')[0] ||'?hei=1280'
            ELSE ''
        END AS IMAGE_LINK_ADDL_1,
        CASE
            WHEN NVL(img.SHOTS,'')!='' AND SPLIT(img.SHOTS,',')[1]!='' THEN 'https://www.madewell.com/images/'|| BASE_COLOR || SPLIT(img.SHOTS,',')[1] ||'?hei=1280'
            ELSE ''
        END AS IMAGE_LINK_ADDL_2,
        CASE
            WHEN NVL(img.SHOTS,'')!='' AND SPLIT(img.SHOTS,',')[2]!='' THEN 'https://www.madewell.com/images/'|| BASE_COLOR ||  SPLIT(img.SHOTS,',')[2] ||'?hei=1280'
            ELSE ''
        END AS IMAGE_LINK_ADDL_3,
        MODIFIED_TITLE AS TITLE,
        CASE
            WHEN NVL(ONFIG,'')!='' AND NVL(cat.LINE_CD_M,'') IN ('MA2','PG2') THEN true
            ELSE false
        END AS DISPLAY_ONFIG,
        LINK,
        CASE 
            WHEN ID IN ('99101776410','99101566093') THEN 'https://qa.madewell.com/giftcard/'
            ELSE 'https://qa.madewell.com/p/' || ITEM_GROUP_ID 
        END AS QA_LINK,
        CASE
            -- WHEN NVL(PRODUCT_TYPE,'')='' THEN 'unisex'
            -- ELSE PRODUCT_TYPE
            -- Commented below CASEs for reverting multiple categories, uncomment code post 2025 peak & remove above 2 lines
            WHEN NVL(PRODUCT_TYPE,'')='' AND NVL(folder.CAT_ID,'')='' THEN 'unisex'
            WHEN NVL(PRODUCT_TYPE,'')!='' AND NVL(folder.CAT_ID,'')='' THEN PRODUCT_TYPE
            WHEN NVL(PRODUCT_TYPE,'')='' AND NVL(folder.CAT_ID,'')!='' THEN folder.CAT_ID
            ELSE PRODUCT_TYPE || ',' || folder.CAT_ID
        END AS CATEGORIES,
        CASE
            WHEN LOWER(TRIM(MODIFIED_DESCRIPTION)) LIKE '%' || LOWER(THIRDDPARTYBRAND) || '&reg;%' THEN REPLACE(TRIM(MODIFIED_DESCRIPTION),'&quot;','''')
            ELSE REPLACE(REPLACE(TRIM(MODIFIED_DESCRIPTION),'&quot;',''''),'&reg;','') 
        END AS DESCRIPTION,
        SALE_PRICE,
        PRICE,
        MIN_CURR_PRICE || '-' || MAX_LIST_PRICE AS PRICE_RANGE,
        CASE
            WHEN CONTAINS(TO_CHAR(SALE_PRICE),'.99') THEN 'markdown'
            ELSE 'full'
        END AS PRICE_TYPE_FULL_OR_ENDS_IN_99,
        CASE
            WHEN PRICE=SALE_PRICE THEN 'sale'
            ELSE 'standard'
        END AS PRICE_TYPE_FULL_OR_LESS_THAN_FULL,
        CAST(ROUND((price - sale_price) / price * 100,2) AS INT) AS PCT_DISCOUNT,
        COLOR,
        COLOR_FAMILY_DESC AS COLOR_GROUPING,
        SIZE,
        CAST(SELLABLE_OH_US AS INT) AS OH_INVENTORY,
        ROUND(BV_RATING,2) AS AVG_RATING,
        BV_COUNT AS RATING_COUNT,
        UPPER(NVL(THIRDDPARTYBRAND,'')) AS THID_PARTY_BRAND,
        CASE
            WHEN NVL(LABEL,'')!='' THEN LABEL
            ELSE 'Classic'
        END AS FIT_TYPE,
        SHIP_METHOD_RESTRICT AS RESTRICTED_SHIP_METHODS,
        CASE
            WHEN LENGTH(NVL(FAMILY_ID,''))=5 THEN FAMILY_ID
            ELSE NULL
        END AS FAMILY_ID,
        CASE
            WHEN ITEM_GROUP_ID!=BASE_STYLE THEN true
            ELSE false
        END AS IS_EXTENDED_STYLE,
        CASE
            WHEN IS_MARKETPLACE='Y' THEN true
            ELSE false
        END AS IS_MARKETPLACE,
        false AS IS_EXCLUDED_FROM_INTL, -- set to default, logic to be updated
        'ALL' AS ALLOWED_COUNTRIES, -- set to default, logic to be updated
        REPLACE(STYLED_WITH_SKUS,',','|') AS STYLED_WITH_ITEMS,
        GENDER,
        CASE
            WHEN IS_BACKORDERED='Y' THEN true
            ELSE false
        END AS IS_BACKORDER,
        CASE
            WHEN CONTAINS(TO_CHAR(SALE_PRICE),'.99') THEN true
            ELSE false
        END AS ENDS_IN_99,
        DISPLAYON AS DISPLAY_ON_SECTIONS,
        COST AS MARGIN,
        cat.CLASS_CD_M || ' - ' || cat.CLASS_NAME AS SAP_CATEGORY,
        cat.CAT_CD_M || ' - ' || cat.CAT_NAME AS SAP_SUBCATEGORY,
        CASE 
            WHEN NVL(base.ONLINE_FROM,'')!='' THEN TO_CHAR(TO_DATE(base.ONLINE_FROM, 'DY MON DD YYYY'), 'YYYY-MM-DD')
            ELSE NULL
        END AS AVAILABILITY_DATE,
        AVAILABILITY,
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
    LEFT JOIN mw_style_color_images img ON base.ITEM_GROUP_ID || '_' || base.COLOR_CD = img.STYLE_COLOR
    LEFT JOIN mw_product_hierarchy cat ON base.ITEM_GROUP_ID = cat.STYLE
    LEFT JOIN int_style_marketplace marketplace ON base.ITEM_GROUP_ID=marketplace.STYLE
    LEFT JOIN int_lily_attributes lily ON base.ID = lily.EAN_UPC
    LEFT JOIN int_style_family_price_range price_range ON base.ITEM_GROUP_ID=price_range.STYLE
    -- Commented below line for reverting multiple categories, uncomment line post 2025 peak
    LEFT JOIN int_style_folder_production folder ON base.ITEM_GROUP_ID=folder.STYLE
    WHERE MISSING_EIEC_ONFIG='N'
    AND (PRICE!=0 AND SALE_PRICE!=0)
    AND NVL(ITEM_GROUP_ID,'')!='' AND NVL(MODIFIED_TITLE,'')!='' AND NVL(MODIFIED_DESCRIPTION,'')!=''
)

SELECT * FROM mkt_monetate_product_base WHERE (DISPLAY_ONFIG=true OR (DISPLAY_ONFIG=false AND IMAGE_EIEC!=''))