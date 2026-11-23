{{
    config(
        materialized='table',
        unique_key='STYLE_COLOR_CODE'
    )
}}

WITH
mkt_product_base_en AS (
    SELECT
        ITEM_GROUP_ID,
        BASE_STYLE,
        TITLE,
        CASE
            WHEN REGEXP_LIKE(SFCC_DESCRIPTION_2,'^<li>') THEN REPLACE(REPLACE(SFCC_DESCRIPTION_2,'<li>',' '),'</li>',' ')
            ELSE REPLACE(REPLACE(REPLACE(REPLACE(SFCC_DESCRIPTION_2,'<li>',''),'</li></ul>','</ul>'),'</li>''',''''),'</li>',' ')
        END AS SFCC_DESCRIPTION_2,
        GENDER,
        PRODUCT_TYPE,
        GTIN,
        COLOR,
        IMAGE_LINK,
        ADDITIONAL_IMAGE_LINK,
        SWATCH_IMAGE_LINK,
        IMAGE_LINK_EXT,
        THIRDDPARTYBRAND,
        SUBSTRING(IMAGE_LINK_EXT,LENGTH('https://www.madewell.com/images/') + 1,POSITION('?' IN IMAGE_LINK_EXT) - LENGTH('https://www.madewell.com/images/') - 1) AS EXT_IMAGE,
        SUBSTRING(ADDITIONAL_IMAGE_LINK,LENGTH('https://www.madewell.com/images/') + 1,POSITION('?' IN ADDITIONAL_IMAGE_LINK) - LENGTH('https://www.madewell.com/images/') - 1) AS ADDITIONAL_IMAGE,
        SUBSTRING(SWATCH_IMAGE_LINK,LENGTH('https://www.madewell.com/images/') + 1,POSITION('?' IN SWATCH_IMAGE_LINK) - LENGTH('https://www.madewell.com/images/') - 1) AS SWATCH_IMAGE,
        SUBSTRING(GTIN,1,5)||'_'||SUBSTRING(GTIN,6,6) AS STYLE_COLOR,
        ROW_NUMBER() OVER (PARTITION BY STYLE_COLOR ORDER BY ID desc) AS ROW_NUM,
        IS_IMAGE_SHOT_EXIST
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE ID NOT IN ('99101566093','99101776410') -- Excluded GCs
),

stg_akamai_shots AS (
    SELECT NAME
    FROM {{ ref('stg_akamai__mw_shots') }}
),

mkt_product_base_en_with_validated_images AS (
    SELECT
        base.*,
        CASE WHEN IS_IMAGE_SHOT_EXIST='Y' THEN IMAGE_LINK ELSE NULL END AS VALID_IMAGE_LINK,
        CASE WHEN swatch_check.NAME IS NOT NULL THEN SWATCH_IMAGE_LINK ELSE NULL END AS VALID_SWATCH_LINK,
        CASE WHEN additional_link_check.NAME IS NOT NULL THEN ADDITIONAL_IMAGE_LINK ELSE NULL END AS VALID_ADDITIONAL_LINK,
        CASE WHEN image_ext_check.NAME IS NOT NULL THEN IMAGE_LINK_EXT ELSE NULL END AS VALID_EXT_LINK
    FROM mkt_product_base_en base
    LEFT JOIN stg_akamai_shots swatch_check on base.SWATCH_IMAGE=swatch_check.NAME
    LEFT JOIN stg_akamai_shots additional_link_check on base.ADDITIONAL_IMAGE=additional_link_check.NAME
    LEFT JOIN stg_akamai_shots image_ext_check on base.EXT_IMAGE=image_ext_check.NAME
),

int_product_hierarchy AS (
    SELECT
        STYLE,
        DIV_NAME,
        LINE_NAME,
        DEPT_NAME,
        CLASS_NAME,
        CAT_NAME
    FROM {{ ref('int_cpr__jc_product_hierarchy') }}
),

int_map_occasion AS (
    SELECT
        STYLE,
        STYLE_OCCASION AS OCCASION
    FROM {{ ref('int_map__mw_style_occasion') }} 
    WHERE LOWER(BRAND_NAME)='madewell'
),

existing_mkt_mw_lily_product_base AS (
    {% if target.name == "qa" %} 
        {% set DB = 'QA_DATASTORE' %}
        {% set SCHEMA = 'MARTS' %}
    {% elif target.name == "prod" %}
        {% set DB = 'PROD_DATASTORE' %}
        {% set SCHEMA = 'MARTS' %}
    {% else %}
        {% set DB = target.database %}
        {% set SCHEMA = target.schema %}        
    {% endif %}
    {% set TABLE_CHECK = adapter.get_relation(
        database=DB,
        schema=SCHEMA,
        identifier='MKT_MW_LILY_PRODUCT_BASE_EN_LAST'
    ) %}
 
    {% if TABLE_CHECK is not none %}
        SELECT * FROM {{ TABLE_CHECK }}
    {% else %}
        SELECT
            CAST(NULL AS STRING)    AS BRAND,
            CAST(NULL AS STRING)    AS STYLE_COLOR_CODE,
            CAST(NULL AS STRING)    AS PARENT_ID,
            CAST(NULL AS STRING)    AS TITLE,
            CAST(NULL AS STRING)    AS DESCRIPTION,
            CAST(NULL AS STRING)    AS GENDER,
            CAST(NULL AS STRING)    AS PRODUCT_TYPE,
            CAST(NULL AS STRING)    AS INTERNAL_PRODUCT_TYPE,
            CAST(NULL AS STRING)    AS CLASS_NAME,
            CAST(NULL AS STRING)    AS CAT_NAME,
            CAST(NULL AS STRING)    AS COLOR_ID,
            CAST(NULL AS STRING)    AS COLOR_NAME,
            CAST(NULL AS STRING)    AS ATTRIBUTES,
            CAST(NULL AS STRING)    AS URLS,
            CAST(NULL AS STRING)    AS LAST_OCCASION
        WHERE FALSE
    {% endif %}
),

mkt_mw_lily_product_base_tmp AS (
    SELECT
        'jcrew_grp' AS BRAND,
        base.STYLE_COLOR AS STYLE_COLOR_CODE,
        base.BASE_STYLE AS PARENT_ID,
        base.TITLE AS TITLE,
        CASE
            WHEN LOWER(TRIM(base.SFCC_DESCRIPTION_2)) LIKE '%' || LOWER(base.THIRDDPARTYBRAND) || '&reg;%' THEN REPLACE(TRIM(base.SFCC_DESCRIPTION_2),'&quot;','''')
            ELSE REPLACE(REPLACE(TRIM(base.SFCC_DESCRIPTION_2),'&quot;',''''),'&reg;','') 
        END AS DESCRIPTION,
        base.GENDER,
        REPLACE(base.PRODUCT_TYPE,'>','~') AS PRODUCT_TYPE,
        NULL AS INTERNAL_PRODUCT_TYPE,
        hierarchy.CLASS_NAME,
        hierarchy.CAT_NAME,
        SUBSTRING(base.GTIN,6,6) AS COLOR_ID,
        base.COLOR AS COLOR_NAME,
        CASE
            WHEN last_base.STYLE_COLOR_CODE IS NULL THEN ''
            ELSE '{\"re-process\":\"false\"}'
        END AS ATTRIBUTES,
        ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(VALID_IMAGE_LINK, VALID_SWATCH_LINK, VALID_EXT_LINK, VALID_ADDITIONAL_LINK),'|') AS URLS,
        occasion.OCCASION
    FROM mkt_product_base_en_with_validated_images base
    LEFT JOIN int_product_hierarchy hierarchy on base.ITEM_GROUP_ID=hierarchy.STYLE
    LEFT JOIN existing_mkt_mw_lily_product_base last_base on base.STYLE_COLOR=last_base.STYLE_COLOR_CODE
    LEFT JOIN int_map_occasion occasion on SUBSTRING(base.STYLE_COLOR,0,5)=occasion.STYLE
    WHERE base.ROW_NUM=1 AND LENGTH(base.STYLE_COLOR)=12
),

mkt_mw_lily_product_base AS (
    SELECT *
    FROM mkt_mw_lily_product_base_tmp
    WHERE ((ATTRIBUTES='' AND NVL(URLS,'')!='' AND NVL(TITLE,'')!='' AND NVL(DESCRIPTION,'')!='' AND NVL(GENDER,'')!='') OR ATTRIBUTES!='')
)

SELECT * FROM mkt_mw_lily_product_base