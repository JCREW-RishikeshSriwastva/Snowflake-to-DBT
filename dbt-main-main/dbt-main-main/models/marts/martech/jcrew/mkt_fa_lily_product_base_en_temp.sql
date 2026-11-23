{{
    config(
        materialized='table',
        unique_key='STYLE_COLOR_CODE'
    )
}}

WITH
int_fa_lily AS (
    SELECT *,
        REPLACE(TRIM(REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(URLS,'https://www\.jcrew\.com/s7-img-facade/', ''),'\\?.*?\\|', '|'),'\\?.*$', '')),'"','') AS CLEAN_URL
    FROM {{ ref('int_fa_lily_product_base_en') }}
),

exploded_current_images AS (
    SELECT STYLE_COLOR_CODE, TRIM(value) AS IMAGE
    FROM int_fa_lily, LATERAL FLATTEN(input => SPLIT(CLEAN_URL, '|')) 
),

agg_current_image AS (
        SELECT STYLE_COLOR_CODE,
            ARRAY_TO_STRING(ARRAY_AGG(image),'|') AS sorted_images
    FROM (SELECT * FROM exploded_current_images ORDER BY IMAGE)
    GROUP BY STYLE_COLOR_CODE
),

int_map_occasion AS (
    SELECT
        STYLE,
        STYLE_OCCASION AS OCCASION
    FROM {{ ref('int_map__style_occasion') }} 
    WHERE LOWER(BRAND_NAME)='factory'
),

existing_mkt_fa_lily_product_base AS (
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
        identifier='MKT_FA_LILY_PRODUCT_BASE_EN_LAST'
    ) %}
 
    {% if TABLE_CHECK is not none %}
        SELECT
            BRAND AS LAST_BRAND,
            STYLE_COLOR_CODE AS LAST_STYLE_COLOR_CODE,
            PARENT_ID AS LAST_PARENT_ID,
            TITLE AS LAST_TITLE,
            DESCRIPTION AS LAST_DESCRIPTION,
            GENDER AS LAST_GENDER,
            PRODUCT_TYPE AS LAST_PRODUCT_TYPE,
            INTERNAL_PRODUCT_TYPE AS LAST_INTERNAL_PRODUCT_TYPE,
            CLASS_NAME AS LAST_CLASS_NAME,
            CAT_NAME AS LAST_CAT_NAME,
            COLOR_ID AS LAST_COLOR_ID,
            COLOR_NAME AS LAST_COLOR_NAME,
            ATTRIBUTES AS LAST_ATTRIBUTES,
            URLS AS LAST_URLS,
            REPLACE(TRIM(REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(URLS,'https://www\.jcrew\.com/s7-img-facade/', ''),'\\?.*?\\|', '|'),'\\?.*$', '')),'"','') AS CLEAN_LAST_URL
        FROM {{ TABLE_CHECK }}
    {% else %}
        SELECT
            CAST(NULL AS STRING)    AS LAST_BRAND,
            CAST(NULL AS STRING)    AS LAST_STYLE_COLOR_CODE,
            CAST(NULL AS STRING)    AS LAST_PARENT_ID,
            CAST(NULL AS STRING)    AS LAST_TITLE,
            CAST(NULL AS STRING)    AS LAST_DESCRIPTION,
            CAST(NULL AS STRING)    AS LAST_GENDER,
            CAST(NULL AS STRING)    AS LAST_PRODUCT_TYPE,
            CAST(NULL AS STRING)    AS LAST_INTERNAL_PRODUCT_TYPE,
            CAST(NULL AS STRING)    AS LAST_CLASS_NAME,
            CAST(NULL AS STRING)    AS LAST_CAT_NAME,
            CAST(NULL AS STRING)    AS LAST_COLOR_ID,
            CAST(NULL AS STRING)    AS LAST_COLOR_NAME,
            CAST(NULL AS STRING)    AS LAST_ATTRIBUTES,
            CAST(NULL AS STRING)    AS LAST_URLS,
            CAST(NULL AS STRING)    AS CLEAN_LAST_URL
        WHERE FALSE
    {% endif %}
),

exploded_last_images AS (
    SELECT LAST_STYLE_COLOR_CODE, TRIM(value) AS IMAGE
    FROM existing_mkt_fa_lily_product_base, LATERAL FLATTEN(input => SPLIT(CLEAN_LAST_URL, '|')) 
),

agg_last_image AS (
    SELECT LAST_STYLE_COLOR_CODE,
    ARRAY_TO_STRING(ARRAY_AGG(image),'|') AS last_sorted_images
    FROM (SELECT * FROM exploded_last_images ORDER BY IMAGE)
    GROUP BY LAST_STYLE_COLOR_CODE
),

fa_lily_product_base_en AS (
    SELECT
        BRAND,
        A.STYLE_COLOR_CODE,
        PARENT_ID,
        TITLE,
        DESCRIPTION,
        GENDER,
        PRODUCT_TYPE,
        INTERNAL_PRODUCT_TYPE,
        CLASS_NAME,
        CAT_NAME,
        COLOR_ID,
        COLOR_NAME,
        CASE
            WHEN (B.LAST_STYLE_COLOR_CODE IS NOT NULL) THEN
                CASE 
                    WHEN (NVL(LAST_TITLE,'')!=NVL(TITLE,'')) OR (NVL(LAST_DESCRIPTION,'')!=NVL(DESCRIPTION,'')) OR (NVL(sorted_images,'')!=NVL(last_sorted_images,'')) THEN '{\"re-process\":\"true\"}'
                    ELSE '{\"re-process\":\"false\"}'
                END
            ELSE ''
        END AS ATTRIBUTES,
        URLS,
        E.OCCASION
    FROM int_fa_lily A
    LEFT JOIN existing_mkt_fa_lily_product_base B on A.STYLE_COLOR_CODE=B.LAST_STYLE_COLOR_CODE
    LEFT JOIN agg_current_image C on A.STYLE_COLOR_CODE=C.STYLE_COLOR_CODE
    LEFT JOIN agg_last_image D on A.STYLE_COLOR_CODE=D.LAST_STYLE_COLOR_CODE
    LEFT JOIN int_map_occasion E on SUBSTRING(A.STYLE_COLOR_CODE,0,5)=E.STYLE
    WHERE ( B.LAST_STYLE_COLOR_CODE IS NOT NULL OR (B.LAST_STYLE_COLOR_CODE IS NULL AND NVL(TRIM(URLS),'')!='' AND NVL(TRIM(TITLE),'')!='' AND NVL(TRIM(DESCRIPTION),'')!='' AND NVL(TRIM(GENDER),'')!=''))
)

SELECT * FROM fa_lily_product_base_en