WITH stg_akamai_videos AS (
    SELECT *
    FROM {{ source('src_akamai_raw', 'jc_akamai_videos') }}
)


SELECT * FROM stg_akamai_videos