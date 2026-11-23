{{
    config(
        materialized='table'
    )
}}

WITH stg_jc_incorrect_family AS (
    SELECT DISTINCT SUBSTRING(FAMILY_DETAIL,14,5) AS STYLE
    FROM {{ ref('stg_sfcc__jc_incorrect_family') }}
    WHERE FAMILY_DETAIL LIKE 'Family ID%'
),

stg_jc_category_extract AS (
    SELECT 
        PRODUCT_ID,
        FAMILY_ID
    FROM {{ ref('stg_sfcc__jc_category_extract') }}
    WHERE NOT PRODUCT_ID IS NULL
    AND NOT FAMILY_ID IS NULL
),

int_style_family AS (
    SELECT
        A.PRODUCT_ID,
        A.FAMILY_ID
    FROM stg_jc_category_extract A
    LEFT JOIN stg_jc_incorrect_family B
    ON A.PRODUCT_ID=B.STYLE
    WHERE B.STYLE IS NULL
)

SELECT * FROM int_style_family