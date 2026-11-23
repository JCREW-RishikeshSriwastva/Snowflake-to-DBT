{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

with fa_product_base_en as (
    select *
    from {{ ref('mkt_fa_product_base_en') }}
),

int_fa_category_id AS (
    SELECT *
    FROM {{ ref('int_cpr__fa_category_id') }}
),

cj_fa_product_base as (
    SELECT  SKU AS ID
            ,TITLE
            ,DESC as DESCRIPTION
            ,REGEXP_REPLACE(REGEXP_REPLACE(GOOGLE_PRODUCT_CATEGORY, '&amp;', '&'),'&gt;', '>' ) AS GOOGLE_PRODUCT_CATEGORY
            ,REGEXP_REPLACE(REGEXP_REPLACE(PRODUCT_TYPE, '&amp;', '&'),'&gt;', '>' ) AS PRODUCT_TYPE
            ,LINK
            ,IMAGE_LINK
            ,CONDITION
            ,PRICE
            ,SALE AS SALE_PRICE
            ,BRAND
            ,MPN
            ,ITEM_GROUP_ID
            ,CASE
                WHEN GENDER='unisex' AND CATEGORY_ID like '%girl%' THEN 'female'
                WHEN GENDER='unisex' AND CATEGORY_ID like '%boy%' THEN 'male'
                ELSE GENDER
            END AS GENDER
            ,AGE_GROUP
            ,COLOR
            ,SIZE
            ,AVAILABILITY
            ,SIZE_TYPE
            ,CASE 
                WHEN AVAILABILITY_DATE IS NOT NULL AND AVAILABILITY_DATE <> '' THEN TO_CHAR(TO_DATE(AVAILABILITY_DATE, 'MM/DD/YYYY'), 'YYYY-MM-DD')
                ELSE NULL
            END AS AVAILABILITY_DATE
            ,REPLACE(IMAGE_LINK, '_m?', '?') AS ADDITIONAL_IMAGE_LINK
            ,'US' AS SIZE_SYSTEM
            ,PRODUCT_TYPE AS CUSTOM_LABEL_0
            ,CASE 
                WHEN PRICE!=SALE_PRICE THEN 'sale'
                ELSE 'regular'
            END AS CUSTOM_LABEL_1
    FROM fa_product_base_en A
    LEFT JOIN int_fa_category_id B ON A.ITEM_GROUP_ID=B.PRODUCT_ID
    WHERE AVAILABILITY != 'out of stock'
    AND SKU NOT IN ('999999508','999999509')
    AND PRICE IS NOT NULL
    AND AVAILABILITY IS NOT NULL
)

select *
from cj_fa_product_base