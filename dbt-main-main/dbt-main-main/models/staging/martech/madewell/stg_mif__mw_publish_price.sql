WITH
stg_mif_mw_publish_price AS (
    SELECT *
    FROM {{ source('src_mw_mif_inv_raw', 'jc_publish_price') }}
    WHERE (_FIVETRAN_DELETED IS NULL OR _FIVETRAN_DELETED = FALSE)
    AND EAN_UPC IS NOT NULL
)

SELECT * FROM stg_mif_mw_publish_price