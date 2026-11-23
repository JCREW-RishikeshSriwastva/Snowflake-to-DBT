WITH
jc_mirakl_sku AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'mirakl_jcrew_sku') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

sku_mirakl_jc AS (
    select
        EAN_UPC,
        PRODUCT_REFERENCES,
        PRODUCT_URL,
        CATEGORY_CODE,
        ACTIVE,
        AUTHORIZED_SHOP_IDS,
        SHOP_ID,
        UPDATE_DATE,
        SHOP_SKUS,
        BRAND,
        VARIANT_GROUP_CODE,
        PRODUCT_DESCRIPTION,
        MIRAKL_UPC,
        CREATE_DATE,
        GTIN,
        MEDIA_URL,
        PRODUCT_TITLE,
        UPDATE_DELETE,
        MIRAKL_CATEGORY,
        SELLER_SKU
    FROM jc_mirakl_sku
    QUALIFY ROW_NUMBER() OVER (PARTITION BY VARIANT_GROUP_CODE ORDER BY UPDATE_DATE DESC) = 1
)

SELECT * FROM sku_mirakl_jc