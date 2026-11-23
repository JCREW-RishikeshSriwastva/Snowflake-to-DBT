WITH
jc_product_publish_price_raw AS(
    SELECT *
    FROM {{ source('src_jc_mif_inv_raw', 'jc_publish_price') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
),

product_publish_price_jc AS(
    SELECT
        STYLE,
        EAN_UPC AS SKU,
        TRIM(TO_CHAR(LIST_PRICE)) AS US_LIST_PRICE,
        TRIM(TO_CHAR(SALE_PRICE)) AS US_SALE_PRICE,
        TRIM(TO_CHAR(CA_LIST_PRICE)) AS CA_LIST_PRICE,
        TRIM(TO_CHAR(CA_SALE_PRICE)) AS CA_SALE_PRICE,
        TRIM(TO_CHAR(CAD_LIST_PRICE)) AS CAD_LIST_PRICE,
        TRIM(TO_CHAR(CAD_SALE_PRICE)) AS CAD_SALE_PRICE,
        TRIM(TO_CHAR(EUR_LIST_PRICE)) AS EUR_LIST_PRICE,
        TRIM(TO_CHAR(EUR_SALE_PRICE)) AS EUR_SALE_PRICE,
        TRIM(TO_CHAR(GBP_LIST_PRICE)) AS GBP_LIST_PRICE, 
        TRIM(TO_CHAR(GBP_SALE_PRICE)) AS GBP_SALE_PRICE, 
        TRIM(TO_CHAR(HKD_LIST_PRICE)) AS HKD_LIST_PRICE,
        TRIM(TO_CHAR(HKD_SALE_PRICE)) AS HKD_SALE_PRICE
        from jc_product_publish_price_raw
        WHERE length(ean_upc)=11
)

SELECT * FROM product_publish_price_jc