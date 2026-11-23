with jc_product_base_ca as (
    SELECT *
    FROM {{ ref('mkt_jc_product_base_ca')}}
)
, cj_jc_product_base_ca as (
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
            ,GENDER
            ,AGE_GROUP
            ,COLOR
            ,SIZE
            ,AVAILABILITY
            ,SIZE_TYPE
            ,AVAILABILITY_DATE
            ,REPLACE(IMAGE_LINK, '_m?', '?') AS ADDITIONAL_IMAGE_LINK
            ,'US' AS SIZE_SYSTEM
            ,PRODUCT_TYPE AS CUSTOM_LABEL_0
            ,CASE 
                WHEN PRICE!=SALE_PRICE THEN 'sale'
                ELSE 'regular'
            END AS CUSTOM_LABEL_1
    FROM jc_product_base_ca
    WHERE AVAILABILITY != 'out of stock'

)
SELECT *
FROM cj_jc_product_base_ca