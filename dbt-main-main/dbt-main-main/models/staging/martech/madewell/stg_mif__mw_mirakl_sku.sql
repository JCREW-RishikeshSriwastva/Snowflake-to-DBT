WITH 
stg_mirakl_sku AS (
    SELECT 
        *
    FROM 
        {{ source('src_mw_mif_raw', 'mirakl_jcrew_sku') }}
    WHERE
        _FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE

)

SELECT 
    * 
FROM 
    stg_mirakl_sku