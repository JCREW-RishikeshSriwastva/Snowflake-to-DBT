WITH stg_akamai_s7 AS (
    SELECT *
    FROM {{ source('src_akamai_raw', 'mw_akamai_images') }}
)


SELECT * FROM stg_akamai_s7