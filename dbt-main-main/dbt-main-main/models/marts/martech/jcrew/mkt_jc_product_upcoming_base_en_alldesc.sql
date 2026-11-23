{{
  config(
    materialized = 'table',
    unique_key='SKU'
    )
}}

WITH 
jc_online_to AS (
    SELECT ID
    FROM {{ ref('ref_mkt_jc_fa_online_to') }}
    WHERE (SELECT {{ dbt_date.today("America/New_York") }}) >= TO_DATE(ONLINETO, 'DD-MM-YYYY')
),

stg_sfcc_category_export AS (
    SELECT DISTINCT STYLE, 'Y' AS ACTIVE_CAT
    FROM {{ ref('int_sfcc__jc_category_export') }}
    WHERE (CATEGORY_ID not like '%b-%' AND CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID not like '%-2')
    UNION
    SELECT DISTINCT STYLE, 'N' AS ACTIVE_CAT
    FROM {{ ref('int_sfcc__jc_upcoming_category_export_raw') }}
    WHERE (CATEGORY_ID not like '%b-%' AND CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID not like '%-2')
    AND STYLE NOT IN (SELECT DISTINCT STYLE
    FROM {{ ref('int_sfcc__jc_category_export') }}
    WHERE (CATEGORY_ID not like '%b-%' AND CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID not like '%-2')
    )
),

int_site_eligibility AS (
    SELECT SKU,
           STYLE,
           JC_UPCOMING_SKU,
            CASE 
                WHEN NVL(SALE,'')='1' THEN true
                ELSE false
            END AS SKU_SALE
    FROM {{ ref('int_cpr__jc_site_eligibility') }}
    WHERE NVL(JC,'')='1' 
    OR (NVL(SALE,'')='1' AND NVL(BRAND,'')='JC')
    OR JC_UPCOMING_SKU='Y'
),

int_jc_sku AS (
  SELECT
    SKU,
    sku.STYLE,
    US_LIST_PRICE,
    US_SALE_PRICE,
    US_PRODUCT_URL,
    CA_LIST_PRICE,
    CA_SALE_PRICE,
    CA_PRODUCT_URL,
    TRIM(COLOR_NAME) AS COLOR_NAME,
    COLOR_CD,
    SIZE_DESC,
    VARIANT,
    SIZE_TYPE,
    US_AVAILABILITY,
    INTL_AVAILABILITY AS CA_AVAILABILITY,
    GENDER,
    AGE,
    CATEGORY,
    {{html_entity_decode('SHORT_DESCRIPTION')}} AS TITLE,
    {{html_entity_decode('LONG_DESCRIPTION_BASE')}} AS DESC,
    {{html_entity_decode('LONG_DESCRIPTION')}} AS LONG_DESCRIPTION,
    {{html_entity_decode('LONG_DESCRIPTION_TECH')}} AS LONG_DESCRIPTION_TECH,
    {{html_entity_decode('LONG_DESCRIPTION_FIT')}} AS LONG_DESCRIPTION_FIT,
    SHIP_RESTRICTED,
    STYLE_INSEAM,
    EXTENDED_SIZE,
    ONLINE_FLAG,
    MERCHATTRCHOICES_BRAND,
    IMAGE_LINK,
    IMAGE_EXT,
    BASE_STYLE,
    COLOR_FAMILY_DESC,
    IS_BACKORDERED,
    OH,
    GENDER2,
    COST,
    IS_FAIRTRADE,
    IS_SUSTAINABLE,
    IS_ORGANIC,
    IS_RECYCLED,
    IS_FINAL_SALE,
    EXCLUDE_PROMO,
    STYLED_WITH_BASE,
    STYLED_WITH,
    OO,
    INVENTORY_DEBUT_DATE,
    PRODUCT_GENDER,
    SHIP_METHOD_EXCL,
    STYLED_WITH_SKUS,
    RAW_LABEL,
    ACTIVE_CAT,
    STYLE_OCCASION,
    STYLE_OCCASION_2,
    OH_INTL,
    BR_FLAG
  FROM {{ ref('int_cpr__jc_sku') }} sku
  INNER JOIN stg_sfcc_category_export cat ON sku.BASE_STYLE=cat.STYLE
  WHERE WEB_ACTIVE_FLAG = '1'
  AND NVL(LABEL,'') NOT LIKE '%classic%'
  AND NVL(IMAGE_LINK,'')!=''
  AND (
        sku.SKU NOT IN (SELECT ID FROM jc_online_to WHERE LENGTH(ID)=11) AND 
        sku.STYLE NOT IN (SELECT ID FROM jc_online_to WHERE LENGTH(ID)=5) AND 
        sku.STYLE||'-'||sku.COLOR_CD NOT IN (SELECT ID FROM jc_online_to WHERE ID LIKE '%-%')
        )
),

int_jc_style_debut_date AS (
  SELECT
    STYLE,
    DEBUT_DATE
  FROM {{ ref('int_cpr__jc_style_debut_date') }}
),

int_jc_style_color_debut_date AS (
  SELECT
    STYLE,
    DEBUT_DATE
  FROM {{ ref('int_cpr__jc_style_debut_date') }}
),

jc_product_base_en AS (
  SELECT
    site.SKU,
    prods.TITLE,
    prods.DESC,
    prods.CATEGORY AS google_product_category,
    prods.CATEGORY AS product_type,
    prods.US_PRODUCT_URL AS LINK,
    prods.CA_PRODUCT_URL AS CA_LINK,
    prods.IMAGE_LINK,
    'New' AS CONDITION,
    US_LIST_PRICE AS PRICE,
    US_SALE_PRICE AS SALE,
    CA_LIST_PRICE AS CA_PRICE,
    CA_SALE_PRICE AS CA_SALE,
    'J.Crew' AS BRAND,
    site.SKU AS MPN,
    site.STYLE AS ITEM_GROUP_ID,
    prods.GENDER,
    prods.AGE AS AGE_GROUP,
    --TRIM(REPLACE(prods.COLOR_NAME,prods.COLOR_CD,'')) AS COLOR,
    CASE
      WHEN LENGTH(prods.COLOR_NAME)>= 6 THEN TRIM(LEFT(prods.COLOR_NAME, LENGTH(prods.COLOR_NAME)-7))
      ELSE TRIM(prods.COLOR_NAME)
    END COLOR,
    prods.SIZE_DESC AS SIZE,
    US_AVAILABILITY AS AVAILABILITY,
    CA_AVAILABILITY,
    '' AS COG,
    '' AS ADWORDS_REDIRECT,
    prods.IMAGE_EXT AS IMAGE_LINK_EXT,
    prods.SIZE_TYPE AS SIZE_TYPE,
    CASE
      WHEN style_color_debut.DEBUT_DATE IS NOT NULL THEN TO_CHAR(style_color_debut.DEBUT_DATE,'MM/DD/YYYY')
      ELSE TO_CHAR(CURRENT_DATE(),'MM/DD/YYYY')
    END AS AVAILABILITY_DATE,
    prods.VARIANT,
    CASE
      WHEN CONTAINS(LOWER(prods.CATEGORY),'swim') THEN 'Swimwear'
      ELSE ''
    END AS CUSTOM_LABEL,
    CASE
      WHEN style_color_debut.DEBUT_DATE IS NOT NULL THEN style_color_debut.DEBUT_DATE
      ELSE CURRENT_DATE()
    END AS RELEASE_DATE,
    CASE
      WHEN US_LIST_PRICE!=US_SALE_PRICE AND NOT CONTAINS(US_SALE_PRICE,'.99') THEN 'yes'
      ELSE 'no'
    END AS IS_PROMO,
    CASE
      WHEN US_LIST_PRICE!=US_SALE_PRICE AND CONTAINS(US_SALE_PRICE,'.99') THEN 'yes'
      ELSE 'no'
    END AS IS_MARKDOWN,
    CASE
      WHEN CA_LIST_PRICE!=CA_SALE_PRICE AND NOT CONTAINS(CA_SALE_PRICE,'.99') THEN 'yes'
      ELSE 'no'
    END AS CA_IS_PROMO,
    CASE
      WHEN CA_LIST_PRICE!=CA_SALE_PRICE AND CONTAINS(CA_SALE_PRICE,'.99') THEN 'yes'
      ELSE 'no'
    END AS CA_IS_MARKDOWN,
    MERCHATTRCHOICES_BRAND,
    BASE_STYLE,
    LONG_DESCRIPTION,
    LONG_DESCRIPTION_TECH,
    LONG_DESCRIPTION_FIT,
    COLOR_FAMILY_DESC,
    OH,
    COLOR_CD,
    IS_BACKORDERED,
    prods.GENDER2,
    prods.COST,
    IS_FAIRTRADE,
    IS_SUSTAINABLE,
    IS_ORGANIC,
    IS_RECYCLED,
    IS_FINAL_SALE,
    EXCLUDE_PROMO,
    STYLED_WITH_BASE,
    STYLED_WITH,
    prods.INVENTORY_DEBUT_DATE,
    OO,
    prods.PRODUCT_GENDER,
    prods.SHIP_METHOD_EXCL,
    prods.STYLED_WITH_SKUS,
    prods.SHIP_RESTRICTED,
    prods.RAW_LABEL AS LABEL,
    SKU_SALE,
    STYLE_OCCASION,
    STYLE_OCCASION_2,
    OH_INTL,
    BR_FLAG
  FROM int_site_eligibility site
  LEFT JOIN int_jc_sku prods ON site.SKU = prods.SKU
  LEFT JOIN int_jc_style_debut_date style_debut ON prods.STYLE = style_debut.STYLE
  LEFT JOIN int_jc_style_color_debut_date style_color_debut ON prods.STYLE || '_' || prods.COLOR_CD = style_color_debut.STYLE
  WHERE
    NVL(prods.SKU,'')!='' AND (JC_UPCOMING_SKU='Y' OR ACTIVE_CAT='N') 
    AND prods.ONLINE_FLAG!=false
)

SELECT * FROM jc_product_base_en