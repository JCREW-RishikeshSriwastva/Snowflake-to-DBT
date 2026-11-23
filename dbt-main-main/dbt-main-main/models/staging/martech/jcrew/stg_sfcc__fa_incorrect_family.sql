WITH fa_incorrect_family AS (
    SELECT *
    FROM {{ source('src_jc_sfcc_raw', 'fa_product_with_incorrect_family_id') }}
)

SELECT * FROM fa_incorrect_family