WITH source AS (
    SELECT 
        {{ dbt_utils.star(from=source('edwprd', 'store_rejected_units')) }}
    FROM {{ source('edwprd', 'store_rejected_units') }}
),

transformed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['shorted_date', 'short_location', 'fulfillment_bucket']) }} as pk,
        shorted_date,
        short_location,
        fulfillment_bucket,
        last_updated,
        reject_count
    FROM source
)

SELECT * FROM transformed