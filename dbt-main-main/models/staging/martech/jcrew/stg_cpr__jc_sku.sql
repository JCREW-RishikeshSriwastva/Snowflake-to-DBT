WITH
jc_sku_raw AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'jc_sku') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

stg_jc_sku AS (
    SELECT
        VARIANT,
        EAN_UPC AS SKU,
        STYLE,
        PRODUCT_DESCRIPTION,
        COLOR_CD,
        COLOR_ABREV,
        COLOR_NUMBER,
        COLOR_NAME,
        COLOR_FAMILY_DESC,
        SIZE_CD,
        SIZE_DESC,
        CREATION_DT,
        DESIGN_SEASON,
        LOAD_DT,
        SIZE_ID,
        WEB_ACTIVE_FLAG,
        GTIN,
        MODIFY_DT
    FROM jc_sku_raw
) 

SELECT * FROM stg_jc_sku