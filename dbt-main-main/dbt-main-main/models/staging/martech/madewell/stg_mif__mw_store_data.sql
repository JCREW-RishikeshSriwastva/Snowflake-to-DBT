WITH stg_mif_mw_store_data AS (
    SELECT *
    FROM {{ source('src_mw_mif_raw', 'store_data') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT *
FROM stg_mif_mw_store_data