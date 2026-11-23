WITH jc_dropship_inventory AS (
    SELECT *
    FROM {{ source('src_jc_mif_raw', 'dropship_inventory') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM jc_dropship_inventory