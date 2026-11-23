WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('src_default_ful_fulfillment', 'ful_fulfillment')) }}
    FROM {{ source('src_default_ful_fulfillment', 'ful_fulfillment') }}
),

renamed AS (
    SELECT
        pk AS fulfillment_pk,
        fulfillment_id AS fulfillment_id,
        total_shorts_quantity,
        ship_from_location_id AS ship_from_store_number,
    FROM source
)

SELECT 
    fulfillment_pk,
    fulfillment_id,
    total_shorts_quantity,
    ship_from_store_number
FROM renamed
