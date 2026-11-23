WITH fa_category_extract AS (
    SELECT *
    FROM {{ source('src_jc_sfcc_raw', 'fa_default_category') }}
)

SELECT * FROM fa_category_extract