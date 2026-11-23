WITH
sku_displayOn AS (
    SELECT *
    FROM {{ source('src_jc_cpr_raw', 'displayon') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)

SELECT * FROM sku_displayOn