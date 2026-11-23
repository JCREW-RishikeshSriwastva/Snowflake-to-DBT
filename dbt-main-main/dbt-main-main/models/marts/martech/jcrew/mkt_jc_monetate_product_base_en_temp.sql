{{
    config(
        materialized='table',
        unique_key='id'
    )
}}

WITH
mkt_jc_product_base AS ( -- Updated ref for Factory
    SELECT *
    FROM {{ ref('mkt_jc_product_base_en') }} A
    LEFT JOIN {{ ref('int_sfcc__jc_style_family') }} B
    ON A.ITEM_GROUP_ID=B.PRODUCT_ID
),

int_style_price_range AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        ROUND(MAX(PRICE),2) AS MAX_LIST_PRICE,
        ROUND(MIN(SALE),2) AS MIN_CURR_PRICE
    FROM mkt_jc_product_base product
    GROUP BY ITEM_GROUP_ID
),

int_family_price_range AS (
    SELECT
        FAMILY_ID AS STYLE,
        ROUND(MAX(PRICE),2) AS MAX_LIST_PRICE,
        ROUND(MIN(SALE),2) AS MIN_CURR_PRICE
    FROM mkt_jc_product_base product
    GROUP BY FAMILY_ID
),

int_style_family_price_range AS (
    SELECT *
    FROM int_family_price_range
    UNION ALL
    SELECT *
    FROM int_style_price_range
    WHERE NOT EXISTS (
        SELECT 1 FROM int_family_price_range WHERE int_family_price_range.STYLE=int_style_price_range.STYLE
    )
),

int_style_hierarchy AS (
    SELECT
        STYLE,
        DEPT_NAME,
        DIV_CD_M || ' - ' || DIV_NAME AS SAP_DIV,
        LINE_CD_M || ' - ' || LINE_NAME AS SAP_LINE,
        DEPT_CD_M || ' - ' || DEPT_NAME AS SAP_DEPT,
        CLASS_CD_M || ' - ' || CLASS_NAME AS SAP_CLASS,
        CAT_CD_M || ' - ' || CAT_NAME AS SAP_CAT,
        DESCRIPTION AS SAP_DESCRIPTION,
        CASE 
            WHEN DEPT_CD_M IN ('AA1','BA1','DH0','DH1','DJ1','EL0A9','EL0C2','EL1A9','EL1C2','HH2','IH2','JH0','JH1','JJ1','JJ2','LL0A9','LL0B5','LL0C2','LL0C6','LL0D4','LL1A9','LL1C2','LL1C6','LL1D4','LL1E4','SH0','SH1','SJ1') THEN 'Y'
            WHEN LINE_CD_M IN ('AA1','BA1','DH0','DH1','DJ1','EL0A9','EL0C2','EL1A9','EL1C2','HH2','IH2','JH0','JH1','JJ1','JJ2','LL0A9','LL0B5','LL0C2','LL0C6','LL0D4','LL1A9','LL1C2','LL1C6','LL1D4','LL1E4','SH0','SH1','SJ1') THEN 'Y'
            ELSE 'N'
        END AS SAP_NON_APP,
        CASE
            WHEN UPPER(DEPT_NAME) LIKE 'W %' THEN INITCAP(SUBSTR(DEPT_NAME,3))
            WHEN UPPER(DEPT_NAME) LIKE 'M %' THEN INITCAP(SUBSTR(DEPT_NAME,3))
            WHEN UPPER(DEPT_NAME) LIKE 'B %' THEN 'Boys ' || INITCAP(SUBSTR(DEPT_NAME,3))
            WHEN UPPER(DEPT_NAME) LIKE 'G %' THEN 'Girls ' || INITCAP(SUBSTR(DEPT_NAME,3))
            WHEN UPPER(DEPT_NAME) LIKE 'WOMENS %' AND TRIM(UPPER(DEPT_NAME))!='WOMENS' THEN INITCAP(SUBSTR(DEPT_NAME,8))
            WHEN UPPER(DEPT_NAME) LIKE 'MENS %' AND TRIM(UPPER(DEPT_NAME))!='MENS' THEN INITCAP(SUBSTR(DEPT_NAME,6))
            WHEN UPPER(DEPT_NAME) LIKE '% WOMENS' AND TRIM(UPPER(DEPT_NAME))!='WOMENS' THEN INITCAP(SUBSTR(DEPT_NAME,1,LENGTH(DEPT_NAME)-7))
            WHEN UPPER(DEPT_NAME) LIKE '% MENS' AND TRIM(UPPER(DEPT_NAME))!='MENS' THEN INITCAP(SUBSTR(DEPT_NAME,1,LENGTH(DEPT_NAME)-5))
            ELSE INITCAP(DEPT_NAME)
        END AS CATEGORY_TITLE
    FROM {{ ref('int_cpr__jc_product_hierarchy') }}
),

int_jc_lilly AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_lily_attributes') }}
),

int_jc_bv_ratings AS (
    SELECT * 
    FROM {{ ref('int_mif__jc_bv_ratings') }}
),

int_sku_displayOn AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_sku_displayOn') }}
),

int_jc_ship_countries AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_ship_countries') }}
),

jc_style_color_images AS (
    SELECT
        A.STYLE_COLOR,
        A.EIEC,
        A.ONFIGM,
        CASE
            WHEN A.ONFIGM='' THEN FALSE
            WHEN A.ONFIGM!='' AND B.STYLE IS NOT NULL AND B.SAP_NON_APP='Y' THEN FALSE
            ELSE TRUE 
        END DISPLAY_ONFIG,
        CASE
            WHEN ONFIGS!='' AND NVL(SPLIT(ONFIGS,',')[0],'')!='' THEN SPLIT(ONFIGS,',')[0]
            ELSE ''
        END AS IMAGE_LINK_ADDL_1,
        CASE
            WHEN ONFIGS!='' AND NVL(SPLIT(ONFIGS,',')[1],'')!='' THEN SPLIT(ONFIGS,',')[1]
            ELSE ''
        END AS IMAGE_LINK_ADDL_2,
        CASE
            WHEN ONFIGS!='' AND NVL(SPLIT(ONFIGS,',')[2],'')!='' THEN SPLIT(ONFIGS,',')[2]
            ELSE ''
        END AS IMAGE_LINK_ADDL_3,
    FROM {{ ref('int_cpr__akamai__jc_style_color') }} A
    LEFT JOIN int_style_hierarchy B ON SUBSTR(A.STYLE_COLOR,0,5)=B.STYLE
),

int_jc_mirakl AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_mirakl_sku') }}
),

int_jc_canonical_cat_id AS (
    SELECT
        STYLE,
        REFINED_COMBINED_CANONICAL_CATEGORY_ID
    FROM {{ ref('int_sfcc__jc_all_combined_categories') }}
),

mkt_jc_monetate AS (
    SELECT
        CASE
            WHEN A.SKU IN ('999999508','999999509') THEN ITEM_GROUP_ID
            ELSE A.ITEM_GROUP_ID || '_' || A.COLOR_CD 
        END AS ITEM_GROUP_ID,
        A.ITEM_GROUP_ID AS PARENT_PRODUCT_ID,
        A.BASE_STYLE AS SUPER_STYLE_ID,
        A.SKU AS ID,
        REPLACE(REPLACE(A.IMAGE_LINK,'"',''),'_m?','?')  AS  IMAGE_LINK,
        A.PRODUCT_TYPE,
        CASE
            WHEN NVL(B.EIEC,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/' || B.EIEC || '?$crop1254$'
            ELSE ''
        END AS IMAGE_EIEC,
        CASE
            WHEN NVL(B.ONFIGM,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/' || B.ONFIGM || '?$crop1254$' 
            ELSE ''
        END AS IMAGE_ONFIG,
        CASE 
            WHEN NVL(B.IMAGE_LINK_ADDL_1,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/' || B.IMAGE_LINK_ADDL_1 || '?$crop1254$'
            ELSE ''
        END AS IMAGE_LINK_ADDL_1,
        CASE 
            WHEN NVL(B.IMAGE_LINK_ADDL_2,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/' || B.IMAGE_LINK_ADDL_2 || '?$crop1254$'
            ELSE ''
        END AS IMAGE_LINK_ADDL_2,
        CASE 
            WHEN NVL(B.IMAGE_LINK_ADDL_3,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/' || B.IMAGE_LINK_ADDL_3 || '?$crop1254$'
            ELSE ''
        END AS IMAGE_LINK_ADDL_3,
        REPLACE(A.TITLE,'"','&quot;') AS TITLE,
        B.DISPLAY_ONFIG,
        A.LINK,
        J.REFINED_COMBINED_CANONICAL_CATEGORY_ID AS CATEGORIES,
        REPLACE(A.DESC,'"','&quot;') AS DESCRIPTION,
        A.SALE AS SALE_PRICE,
        A.PRICE AS PRICE,
        C.MIN_CURR_PRICE || '-' || C.MAX_LIST_PRICE  AS PRICE_RANGE,
        CASE
            WHEN CONTAINS(TO_CHAR(A.SALE),'.99') THEN 'markdown'
            ELSE 'full'
        END AS PRICE_TYPE_FULL_OR_ENDS_IN_99,
        CASE
            WHEN A.PRICE=A.SALE THEN 'sale'
            ELSE 'standard'
        END AS PRICE_TYPE_FULL_OR_LESS_THAN_FULL,
        CAST(ROUND((A.PRICE - A.SALE) / A.PRICE * 100,2) AS INT) AS PCT_DISCOUNT,
        A.COLOR,
        A.COLOR_FAMILY_DESC AS COLOR_GROUPING,
        A.SIZE,
        A.OH AS OH_INVENTORY,
        D.AVERAGE_USER_RATING AS AVG_RATING,
        D.TOTAL_REVIEWS AS RATING_COUNT,
        A.MERCHATTRCHOICES_BRAND AS THID_PARTY_BRAND,
        CASE
            WHEN NVL(A.LABEL,'')!='' THEN A.LABEL
            ELSE 'Classic' 
        END AS FIT_TYPE,
        REPLACE(A.SHIP_METHOD_EXCL,',','|') AS RESTRICTED_SHIP_METHODS,
        A.FAMILY_ID AS FAMILY_ID,
        CASE 
            WHEN A.ITEM_GROUP_ID!=A.BASE_STYLE THEN true
            ELSE false
        END AS IS_EXTENDED_STYLE,
        CASE
            WHEN E.STYLE IS NOT NULL THEN true
            ELSE false
        END AS IS_MARKETPLACE,
        CASE
            WHEN NVL(I.EXCLUDED_ALL_COUNTRIES,'')='Y' THEN true
            ELSE false
        END AS IS_EXCLUDED_FROM_INTL,
        CASE
            WHEN NVL(I.ALLOWED_COUNTRIES,'')!='' THEN I.ALLOWED_COUNTRIES 
            ELSE 'ALL'
        END AS ALLOWED_COUNTRIES,
        REPLACE(A.STYLED_WITH_SKUS,',','|') AS STYLED_WITH_ITEMS,
        CASE 
            WHEN NVL(A.PRODUCT_GENDER,'')='Women' THEN 'Womens'
            WHEN NVL(A.PRODUCT_GENDER,'')='Men' THEN 'Mens'
            WHEN NVL(A.PRODUCT_GENDER,'')='Baby' THEN 'Babies'
            ELSE A.PRODUCT_GENDER
        END AS GENDER,
        CASE
            WHEN NVL(A.AVAILABILITY,'')='preorder' THEN true
            ELSE false
        END AS IS_BACKORDER,
        CASE
            WHEN CONTAINS(TO_CHAR(A.SALE),'.99') THEN true
            ELSE false
        END AS ENDS_IN_99,
        F.DISPLAYON  AS DISPLAY_ON_SECTIONS,
        A.COST AS MARGIN,
        G.SAP_CLASS AS SAP_CATEGORY,
        G.SAP_CAT AS SAP_SUBCATEGORY,
        CASE 
            WHEN A.AVAILABILITY_DATE IS NOT NULL AND A.AVAILABILITY_DATE <> '' THEN TO_CHAR(TO_DATE(A.AVAILABILITY_DATE, 'MM/DD/YYYY'), 'YYYY-MM-DD')
            ELSE NULL
        END AS AVAILABILITY_DATE,
        A.AVAILABILITY AS AVAILABILITY,
        H.BACK_STYLE AS LILY_BACK_STYLE,
        H.COLOR_FAMILY AS LILY_COLOR_FAMILY,
        H.COVERAGE AS LILY_COVERAGE,
        H.DENIM_COLOR AS LILY_DENIM_COLOR,
        H.DENIM_WASH AS LILY_DENIM_WASH,
        H.DETAILS AS LILY_DETAILS,
        H.EMBELLISHMENTS AS LILY_EMBELLISHMENTS,
        H.FABRIC_CONTENT AS LILY_FABRIC_CONTENT,
        H.FABRIC_QUALITY AS LILY_FABRIC_QUALITY,
        H.FIT AS LILY_FIT,
        H.HEEL_HEIGHT AS LILY_HEEL_HEIGHT,
        H.LENGTH AS LILY_LENGTH,
        H.MATERIAL AS LILY_MATERIAL,
        H.NECK_STYLE AS LILY_NECK_STYLE,
        H.OCCASION AS LILY_OCCASION,
        H.PATTERN AS LILY_PATTERNS_PRINT,
        H.RISE AS LILY_RISE,
        H.SLEEVE_lENGTH AS LILY_SLEEVE_LENGTH,
        H.SLEEVE_STYLE AS LILY_SLEEVE_STYLE,
        H.STRAP_DETAIL AS LILY_STRAP_DETAIL,
        H.STRETCH AS LILY_STRETCH,
        H.STYLE AS LILY_STYLE,
        CASE 
            WHEN TRIM(NVL(PDP_CATEGORY,''))!='' THEN 'https://www.jcrew.com/plp/' || PDP_CATEGORY
            ELSE NULL
        END AS category_url,
        REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(CATEGORY_TITLE, '(^|\\s)(Jc)(\\s|$)', '\\1JC\\3'), '(^|\\s)(Fa)(\\s|$)', '\\1FA\\3'), '(^|\\s)(Mw)(\\s|$)', '\\1MW\\3') AS category_title
    FROM mkt_jc_product_base A
    LEFT JOIN jc_style_color_images B ON (A.ITEM_GROUP_ID || '_' || A.COLOR_CD)=B.STYLE_COLOR
    LEFT JOIN int_style_family_price_range C on A.ITEM_GROUP_ID=C.STYLE
    LEFT JOIN int_jc_bv_ratings D ON A.ITEM_GROUP_ID=D.STYLE
    LEFT JOIN int_jc_mirakl E ON A.ITEM_GROUP_ID=E.STYLE
    LEFT JOIN int_sku_displayOn F ON A.SKU=F.SKU
    LEFT JOIN int_style_hierarchy G ON A.ITEM_GROUP_ID=G.STYLE
    LEFT JOIN int_jc_lilly H ON A.SKU=H.EAN_UPC
    LEFT JOIN int_jc_ship_countries I ON A.ITEM_GROUP_ID=I.STYLE
    LEFT JOIN int_jc_canonical_cat_id J ON A.ITEM_GROUP_ID=J.STYLE
    WHERE (PRICE>0 AND SALE_PRICE>0)
)

SELECT * FROM mkt_jc_monetate