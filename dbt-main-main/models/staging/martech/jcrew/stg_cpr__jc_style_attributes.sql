WITH
jc_style_ext_attrib_raw AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'jc_product_ext_attrib') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

style_ext_attrib_jc AS (
    select STYLE,
        SHORT_DESCRIPTION,
        LONG_DESCRIPTION,
        LONG_DESCRIPTION_TECH,
        LONG_DESCRIPTION_FIT,
        ONLINE_FLAG,
        DELETE_FLAG,
        DEBUT_DATE,
        SHIP_RESTRICTED,
        STYLE_INSEAM,
        EXTENDED_SIZE,
        PARENTPRODUCT_EXTENDED_SIZE,
        MERCHATTRCHOICES_BRAND,
        DEFAULT_COLOR_CODE,
        STYLE_ECO1, 
        STYLE_ECO2, 
        STYLE_ECO3,
        STYLED_WITH_SKUS,
        IS_FINAL_SALE,
        EXCLUDE_PROMO,
        PRODUCT_GENDER,
        SHIP_METHOD_EXCL,
        STYLE_OCCASION,
        STYLE_OCCASION_2
    FROM jc_style_ext_attrib_raw ext
)

SELECT * FROM style_ext_attrib_jc