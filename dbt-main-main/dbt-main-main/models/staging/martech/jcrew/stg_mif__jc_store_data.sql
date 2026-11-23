WITH stg_mif_jc_store_data AS (
    SELECT *
    FROM {{ source('src_jc_mif_raw', 'store_data') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT *
FROM stg_mif_jc_store_data