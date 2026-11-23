WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('src_default_ful_fulfillment', 'ful_fulfillment_line_shorts')) }}
    FROM {{ source('src_default_ful_fulfillment', 'ful_fulfillment_line_shorts') }}
),

renamed AS (
    SELECT
        fulfillment_line_pk,
        created_timestamp,
        TO_DATE(CONVERT_TIMEZONE('UTC','America/New_York',created_timestamp::timestamp_ntz)) AS shorted_date
    FROM source
)

SELECT 
    *
FROM renamed
