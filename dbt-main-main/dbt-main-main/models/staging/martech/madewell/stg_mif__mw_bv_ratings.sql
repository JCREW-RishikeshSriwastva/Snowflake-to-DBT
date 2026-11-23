WITH
stg_mif_mw_bv_ratings AS (
    SELECT 
        *
    FROM {{ source('src_mw_mif_raw', 'pers_bv_product_ratings') }}
)

SELECT 
    *
FROM
    stg_mif_mw_bv_ratings