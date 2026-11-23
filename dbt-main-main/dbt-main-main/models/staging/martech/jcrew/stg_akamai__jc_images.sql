WITH stg_akamai_images AS (
    SELECT *
    FROM {{ source('src_akamai_raw', 'jc_akamai_images') }}
)


SELECT * FROM stg_akamai_images