WITH jc_incorrect_family AS (
    SELECT *
    FROM {{ source('src_jc_sfcc_raw', 'jc_product_with_incorrect_family_id') }}
)

SELECT * FROM jc_incorrect_family