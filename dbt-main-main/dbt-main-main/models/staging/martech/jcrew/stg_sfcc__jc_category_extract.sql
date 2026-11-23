WITH jc_category_extract AS (
    SELECT *
    FROM {{ source('src_jc_sfcc_raw', 'jc_default_category') }}
)

SELECT * FROM jc_category_extract