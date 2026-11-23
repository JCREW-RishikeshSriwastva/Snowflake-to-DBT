WITH stg_mif_jc_blue_in_str_inv AS (
    SELECT *
    FROM {{ source('src_jc_mif_raw', 'jc_blue_in_str_inv') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT *
FROM stg_mif_jc_blue_in_str_inv