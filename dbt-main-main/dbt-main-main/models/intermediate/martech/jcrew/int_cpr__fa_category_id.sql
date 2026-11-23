{{
    config(
        materialized='table'
    )
}}

WITH stg_fa_category_extract AS (
    SELECT
        PRODUCT_ID,
        CASE
            WHEN DEFAULT_CATEGORY_ID_OVERRIDE IS NOT NULL AND REGEXP_COUNT(DEFAULT_CATEGORY_ID_OVERRIDE, '\\~')<=4 THEN REPLACE(DEFAULT_CATEGORY_ID_OVERRIDE,'~','>')
            WHEN DEFAULT_CATEGORY_ID_OVERRIDE IS NOT NULL AND REGEXP_COUNT(DEFAULT_CATEGORY_ID_OVERRIDE, '\\~')>4 
                THEN SPLIT(DEFAULT_CATEGORY_ID_OVERRIDE,'~')[0]||'>'||SPLIT(DEFAULT_CATEGORY_ID_OVERRIDE,'~')[1]||'>'||SPLIT(DEFAULT_CATEGORY_ID_OVERRIDE,'~')[2]||'>'||SPLIT(DEFAULT_CATEGORY_ID_OVERRIDE,'~')[3]||'>'||SPLIT(DEFAULT_CATEGORY_ID_OVERRIDE,'~')[4]
            WHEN REGEXP_COUNT(DEFAULT_CATEGORY_ID, '\\~')<=4 THEN REPLACE(DEFAULT_CATEGORY_ID,'~','>')
            WHEN REGEXP_COUNT(DEFAULT_CATEGORY_ID, '\\~')>4 
                THEN SPLIT(DEFAULT_CATEGORY_ID,'~')[0]||'>'||SPLIT(DEFAULT_CATEGORY_ID,'~')[1]||'>'||SPLIT(DEFAULT_CATEGORY_ID,'~')[2]||'>'||SPLIT(DEFAULT_CATEGORY_ID,'~')[3]||'>'||SPLIT(DEFAULT_CATEGORY_ID,'~')[4]
        END AS CATEGORY_ID
    FROM (
            SELECT
                PRODUCT_ID,
                REPLACE(DEFAULT_CATEGORY_ID,'|','~') AS DEFAULT_CATEGORY_ID,
                REPLACE(DEFAULT_CATEGORY_ID_OVERRIDE,'|','~') AS DEFAULT_CATEGORY_ID_OVERRIDE
            FROM
            {{ ref('stg_sfcc__fa_category_extract') }}
            WHERE (DEFAULT_CATEGORY_ID IS NOT NULL OR DEFAULT_CATEGORY_ID_OVERRIDE IS NOT NULL)
        )
),

stg_sfcc_category_export AS (
    SELECT 
        STYLE,
        CASE
            WHEN CATEGORY_ID LIKE 'mixed|%' THEN REPLACE(CATEGORY_ID,'mixed|','shop|')
            ELSE CATEGORY_ID
        END AS MOD_CATEGORY_ID,
        CASE
            WHEN MOD_CATEGORY_ID IS NOT NULL AND REGEXP_COUNT(MOD_CATEGORY_ID, '\\|')<=4 THEN REPLACE(MOD_CATEGORY_ID,'|','>')
            WHEN MOD_CATEGORY_ID IS NOT NULL AND REGEXP_COUNT(MOD_CATEGORY_ID, '\\|')>4 
                THEN SPLIT(MOD_CATEGORY_ID,'|')[0]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[1]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[2]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[3]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[4]
        END AS STYLE_CATEGORY_ID
    FROM {{ ref('int_sfcc__fa_category_export') }}
    WHERE (CATEGORY_ID not like '%b-%' AND CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID like '%categories%' AND CATEGORY_ID NOT like '%-2')
    AND STYLE NOT IN (SELECT PRODUCT_ID FROM stg_fa_category_extract)
    QUALIFY ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY LENGTH(CATEGORY_ID) DESC) = 1
),

stg_sfcc_category_export_upcoming AS (
    SELECT 
        STYLE,
        CASE
            WHEN CATEGORY_ID LIKE 'mixed|%' THEN REPLACE(CATEGORY_ID,'mixed|','shop|')
            ELSE CATEGORY_ID
        END AS MOD_CATEGORY_ID,
        CASE
            WHEN MOD_CATEGORY_ID IS NOT NULL AND REGEXP_COUNT(MOD_CATEGORY_ID, '\\|')<=4 THEN REPLACE(MOD_CATEGORY_ID,'|','>')
            WHEN MOD_CATEGORY_ID IS NOT NULL AND REGEXP_COUNT(MOD_CATEGORY_ID, '\\|')>4 
                THEN SPLIT(MOD_CATEGORY_ID,'|')[0]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[1]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[2]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[3]||'>'||SPLIT(MOD_CATEGORY_ID,'|')[4]
        END AS STYLE_CATEGORY_ID
    FROM {{ ref('int_sfcc__fa_upcoming_category_export_raw') }}
    WHERE (CATEGORY_ID not like '%b-%' AND CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID like '%categories%' AND CATEGORY_ID NOT like '%-2')
    AND STYLE NOT IN (SELECT PRODUCT_ID FROM stg_fa_category_extract)
    AND STYLE NOT IN (SELECT STYLE FROM stg_sfcc_category_export)
    QUALIFY ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY LENGTH(CATEGORY_ID) DESC) = 1
),

int_jc_category_id AS (
    SELECT PRODUCT_ID,CATEGORY_ID
    FROM stg_fa_category_extract
    UNION
    SELECT STYLE,STYLE_CATEGORY_ID
    FROM stg_sfcc_category_export
    UNION
    SELECT STYLE,STYLE_CATEGORY_ID
    FROM stg_sfcc_category_export_upcoming
)

SELECT * FROM int_jc_category_id