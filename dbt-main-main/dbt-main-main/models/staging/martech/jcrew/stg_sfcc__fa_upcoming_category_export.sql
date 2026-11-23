WITH jcrew_category_export AS (
    select "CATEGORY-ASSIGNMENT@CATEGORY-ID" AS CATEGORY_ID
            ,"CATEGORY-ASSIGNMENT@PRODUCT-ID" AS PRODUCT_ID
            ,left("CATEGORY-ASSIGNMENT@PRODUCT-ID",5) AS STYLE
    from {{ source('src_jc_sfcc_raw', 'flattened_category_export_preview_factory') }}
    where "CATEGORY-ASSIGNMENT@CATEGORY-ID" is not null
)

SELECT * FROM jcrew_category_export