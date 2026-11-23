WITH
jc_sku_price_raw AS(
    SELECT *
    FROM {{ source('src_jc_mif_inv_raw', 'jc_sku_price') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
    AND length(ean_upc)=11
)

SELECT * FROM jc_sku_price_raw