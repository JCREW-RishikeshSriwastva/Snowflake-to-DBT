WITH
jc_product_raw AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'jc_product') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

stg_product_jc AS (
    SELECT  
        STYLE,
        REPLACE(PRODUCT_DESCRIPTION, '\t', '') AS PRODUCT_DESCRIPTION,
        MERCHANT_HIER_DIV_CD,
        MERCHANT_HIER_LINE_CD,
        MERCHANT_HIER_DEPT_CD,
        MERCHANT_HIER_CLASS_CD,
        MERCHANT_HIER_CAT_CD,
        HEMMING_FLAG,
        BOXABLE_FLAG,
        MONOGRAMMABLE_FLAG,
        SPECIAL_HANDLING,
        TAX_CLASS,
        TAX_RATE,
        EXTENDED_SIZE,
        LOAD_DT,
        CASE
            WHEN WEB_ACTIVE_FLAG='1' THEN '1'
            ELSE '0'
        END WEB_ACTIVE_FLAG,
        BRAND_CODE,
        MODIFY_DT
    FROM
        jc_product_raw
)

SELECT * FROM stg_product_jc