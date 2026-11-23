WITH
stg_mif_mw_sku_price AS (
    SELECT
        *
    FROM {{ source('src_mw_mif_inv_raw', 'jc_sku_price') }}
    WHERE 
        _FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE
)

SELECT 
    * 
FROM 
    stg_mif_mw_sku_price