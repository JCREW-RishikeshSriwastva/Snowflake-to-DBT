WITH
mw_product_attribute AS (
    SELECT 
        *
    FROM {{ source('src_mw_mif_raw', 'jc_product_attribute') }}
    WHERE
        _FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE
)

SELECT 
    * 
FROM 
    mw_product_attribute