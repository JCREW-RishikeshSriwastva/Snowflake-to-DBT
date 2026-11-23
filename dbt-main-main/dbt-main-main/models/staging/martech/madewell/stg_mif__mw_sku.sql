WITH
stg_mif_mw_sku AS (
    SELECT 
        *
    FROM {{ source('src_mw_mif_raw', 'jc_sku') }}
    WHERE 
     (_FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE)
)

SELECT 
    * 
FROM 
    stg_mif_mw_sku
