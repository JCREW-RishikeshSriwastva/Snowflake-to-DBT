{{
    config(
        materialized='table',
        unique_key = 'ID'
    )
}}

WITH
mw_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE IS_IMAGE_SHOT_EXIST='Y'
    AND LINK NOT LIKE '%staging%'
    AND PRICE IS NOT NULL
    AND NVL(IMAGE_LINK,'')!=''
    AND ID NOT IN ('99101566093','99101776410') -- Excluded GCs
),

cj_mw_product_base_en AS (
    SELECT
        ID,
        TITLE,
        DESCRIPTION,
        REGEXP_REPLACE(REGEXP_REPLACE(PRODUCT_TYPE, '&amp;', '&'),'&gt;', '>' ) AS GOOGLE_PRODUCT_CATEGORY,
        REGEXP_REPLACE(REGEXP_REPLACE(PRODUCT_TYPE, '&amp;', '&'),'&gt;', '>' ) AS PRODUCT_TYPE,
        LINK,
        IMAGE_LINK,
        CONDITION,
        PRICE,
        SALE_PRICE,
        BRAND,
        MPN,
        ITEM_GROUP_ID,
        GENDER,
        AGE_GROUP,
        COLOR,
        SIZE,
        AVAILABILITY,
        SIZE_TYPE,
        CASE
            WHEN NVL(AVAILABILITY_DATE,'')!='' THEN
                SPLIT(AVAILABILITY_DATE, '/')[3] || '-' ||             
                SPLIT(AVAILABILITY_DATE, '/')[1] || '-' ||             
                SPLIT(AVAILABILITY_DATE, '/')[2]
            ELSE NULL
        END AS AVAILABILITY_DATE,
        REPLACE(IMAGE_LINK, '_m?', '?') AS ADDITIONAL_IMAGE_LINK,
        'US' AS SIZE_SYSTEM,
        PRODUCT_TYPE AS CUSTOM_LABEL_0,
        CASE 
            WHEN PRICE!=SALE_PRICE THEN 'sale'
            ELSE 'regular'
        END AS CUSTOM_LABEL_1
    FROM mw_product_base_en
    WHERE AVAILABILITY IS NOT NULL
)

SELECT * FROM cj_mw_product_base_en