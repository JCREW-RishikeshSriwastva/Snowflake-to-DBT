WITH 
stg_mif_mw_web_inv AS (
    SELECT 
        *
    FROM 
        {{ source('src_mw_mif_inv_raw', 'jc_web_inventory') }}
    WHERE 
        _FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE
)

SELECT 
    *
FROM
    stg_mif_mw_web_inv