WITH jc_allowed_countries AS (
    SELECT *
    FROM {{ source('src_jc_sfcc_raw', 'jc_allowed_countries') }}
)

SELECT * FROM jc_allowed_countries