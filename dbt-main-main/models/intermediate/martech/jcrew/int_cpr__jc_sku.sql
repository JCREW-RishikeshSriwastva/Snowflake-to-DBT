{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
stg_jc_sku_raw AS (
    SELECT
        *,
        CASE
            WHEN LENGTH(COLOR_NAME)>=6 THEN SUBSTR(COLOR_NAME,1,LENGTH(COLOR_NAME)-7)
            ELSE COLOR_NAME
        END AS COLOR_NAME_URL
    FROM {{ ref('int_cpr__jc_sku_with_image_link') }}
),

int_style_hierarchy_jc_raw AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_product_hierarchy') }}
),

int_sku_price AS (
    SELECT *
    FROM {{ ref('int_mif__jc_sku_price') }}
),

stg_style_attributes_jc AS (
    SELECT *
    from {{ ref('int_cpr__jc_style_attributes') }}
),

int_style_lable_jc AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_style') }}
),

int_jc_sku_inv AS (
  SELECT
    SKU,
    OH::INTEGER AS OH,
    OO::INTEGER AS OO,
    SELLABLE_OH_INTL::INTEGER AS OH_INTL,
    US_AVAILABILITY,
    INTL_AVAILABILITY,
    IS_BACKORDERED,
    TO_DATE(INIT_INVENTORY_RCV_DATE) as INIT_INVENTORY_RCV_DATE,
    BR_FLAG
  FROM {{ ref('int_cpr__mif__jc_sku_inv') }}
),

int_pdp_link AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_pdp_links') }}
),

int_sku_jc AS (
    SELECT
        A.STYLE,
        A.SKU,
        VARIANT,
        A.GTIN,
        WEB_ACTIVE_FLAG,
        COLOR_CD,
        COLOR_ABREV,
        COLOR_NUMBER,
        COLOR_NAME,
        COLOR_FAMILY_DESC,
        SIZE_CD,
        SIZE_DESC,
        B.BRAND,
        US_LIST_PRICE::NUMBER(28,2) AS US_LIST_PRICE,
        US_SALE_PRICE::NUMBER(28,2) AS US_SALE_PRICE,
        CA_LIST_PRICE::NUMBER(28,2) AS CA_LIST_PRICE,
        CA_SALE_PRICE::NUMBER(28,2) AS CA_SALE_PRICE,
        C.COST::NUMBER(28,2) AS COST,
        D.STYLE_INSEAM,
        CASE
            WHEN NVL(PDP.PDP_LINK,'')!='' THEN PDP.PDP_LINK
            WHEN NVL(F.BASE,'')!='' THEN '/p/' || F.BASE
            ELSE '/p/' || A.STYLE
        END URL_INT,
        CASE
            WHEN NVL(COLOR_NAME_URL,'')!='' THEN URL_INT || '?color_name=' || REPLACE(LOWER(TRIM(COLOR_NAME_URL)),' ','-')
            ELSE URL_INT
        END URL_INT1,
        CASE
            WHEN NVL(SIZE_DESC,'')!='' AND NOT CONTAINS(URL_INT1,'?') THEN URL_INT1 || '?N=' || REPLACE(TRIM(SIZE_DESC),' ','%20')
            WHEN NVL(SIZE_DESC,'')!='' AND CONTAINS(URL_INT1,'?') THEN URL_INT1 || '&N=' || REPLACE(TRIM(SIZE_DESC),' ','%20')
            ELSE URL_INT1
        END URL_INT2,
        CASE
            WHEN NVL(F.RAW_LABEL,'')!='' AND NOT CONTAINS(URL_INT2,'?') THEN URL_INT2 || '?fit=' || REPLACE(TRIM(F.RAW_LABEL),' ','%20')
            WHEN NVL(F.RAW_LABEL,'')!='' AND CONTAINS(URL_INT2,'?') THEN URL_INT2 || '&fit=' || REPLACE(TRIM(F.RAW_LABEL),' ','%20')
            ELSE URL_INT2
        END URL_INT3,
        CASE
            WHEN RIGHT(NVL(US_SALE_PRICE,''),3)='.99' AND NOT CONTAINS(URL_INT3,'?')  THEN URL_INT3 || '?sale=true'
            WHEN RIGHT(NVL(US_SALE_PRICE,''),3)='.99' AND CONTAINS(URL_INT3,'?')  THEN URL_INT3 || '&sale=true'
            ELSE URL_INT3
        END URL_US,
        CASE
            WHEN RIGHT(NVL(CA_SALE_PRICE,''),3)='.99' AND NOT CONTAINS(URL_INT3,'?')  THEN URL_INT3 || '?sale=true'
            WHEN RIGHT(NVL(CA_SALE_PRICE,''),3)='.99' AND CONTAINS(URL_INT3,'?')  THEN URL_INT3 || '&sale=true'
            ELSE URL_INT3
        END URL_CA,
        CASE
            WHEN NVL(B.BRAND,'')='JC' AND NVL(URL_US,'')!='' THEN 'https://www.jcrew.com' || URL_US
            WHEN NVL(B.BRAND,'')='FA' AND NVL(URL_US,'')!='' THEN 'https://factory.jcrew.com' || URL_US
            ELSE ''
        END US_PRODUCT_URL,
        CASE
            WHEN NVL(B.BRAND,'')='JC' AND NVL(URL_CA,'')!='' THEN 'https://www.jcrew.com/ca' || URL_CA
            WHEN NVL(B.BRAND,'')='FA' AND NVL(URL_CA,'')!='' THEN 'https://factory.jcrew.com/ca' || URL_CA
            ELSE ''
        END CA_PRODUCT_URL,
        CASE
            WHEN NVL(F.LABEL,'')!='' THEN LOWER(F.LABEL)
            ELSE 'regular'
        END SIZE_TYPE,
        LABEL,
        CASE
            WHEN NVL(F.BASE,'')!='' THEN F.BASE
            ELSE A.STYLE
        END BASE_STYLE,
        GENDER,
        AGE,
        CATEGORY,
        DESCRIPTION,
        DIV_NAME,
        DIV_CD_M,
        LINE_NAME,
        LINE_CD_M,
        DEPT_NAME,
        DEPT_CD_M,
        CLASS_NAME,
        CLASS_CD_M,
        CAT_NAME,
        CAT_CD_M,
        D.SHORT_DESCRIPTION,
        D.LONG_DESCRIPTION_BASE,
        D.LONG_DESCRIPTION,
        D.LONG_DESCRIPTION_TECH,
        D.LONG_DESCRIPTION_FIT,
        D.ONLINE_FLAG,
        D.DELETE_FLAG,
        D.DEBUT_DATE,
        D.SHIP_RESTRICTED,
        D.EXTENDED_SIZE,
        D.PARENTPRODUCT_EXTENDED_SIZE,
        D.MERCHATTRCHOICES_BRAND,
        inv.OH,
        inv.OO,
        inv.OH_INTL,
        inv.US_AVAILABILITY,
        inv.INTL_AVAILABILITY,
        CASE
            WHEN NVL(IMAGE_LINK,'')!='' AND NVL(B.BRAND,'')='JC' THEN REPLACE(IMAGE_LINK,'{domain}','www')
            WHEN NVL(IMAGE_LINK,'')!='' AND NVL(B.BRAND,'')='FA' THEN REPLACE(IMAGE_LINK,'{domain}','factory')
            ELSE ''
        END AS IMAGE_LINK,
        CASE
            WHEN NVL(IMAGE_EXT,'')!='' AND NVL(B.BRAND,'')='JC' THEN REPLACE(IMAGE_EXT,'{domain}','www')
            WHEN NVL(IMAGE_EXT,'')!='' AND NVL(B.BRAND,'')='FA' THEN REPLACE(IMAGE_EXT,'{domain}','factory')
            ELSE ''
        END AS IMAGE_EXT,
        inv.IS_BACKORDERED,
        B.GENDER2,
        D.IS_FAIRTRADE,
        D.IS_SUSTAINABLE,
        D.IS_ORGANIC,
        D.IS_RECYCLED,
        D.IS_FINAL_SALE,
        D.EXCLUDE_PROMO,
        D.STYLED_WITH_BASE,
        D.STYLED_WITH,
        inv.INIT_INVENTORY_RCV_DATE AS INVENTORY_DEBUT_DATE,
        D.PRODUCT_GENDER,
        D.SHIP_METHOD_EXCL,
        D.STYLED_WITH_SKUS,
        F.RAW_LABEL,
        D.STYLE_OCCASION,
        D.STYLE_OCCASION_2,
        inv.BR_FLAG,
        PDP_CATEGORY
    FROM stg_jc_sku_raw A 
    LEFT JOIN int_style_hierarchy_jc_raw B ON A.STYLE=B.STYLE
    LEFT JOIN int_sku_price C ON A.SKU=C.SKU
    LEFT JOIN stg_style_attributes_jc D ON A.STYLE=D.STYLE
    LEFT JOIN int_style_lable_jc F ON A.STYLE=F.EXT
    LEFT JOIN int_jc_sku_inv inv on A.SKU=inv.SKU
    LEFT JOIN int_pdp_link pdp ON A.STYLE=pdp.STYLE
)
SELECT * FROM int_sku_jc