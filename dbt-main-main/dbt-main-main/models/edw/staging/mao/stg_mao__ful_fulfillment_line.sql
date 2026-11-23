WITH source AS (
    SELECT     
        {{ dbt_utils.star(from=source('src_default_ful_fulfillment', 'ful_fulfillment_line')) }}
    FROM {{ source('src_default_ful_fulfillment', 'ful_fulfillment_line') }}
),

renamed AS (
    SELECT 
        pk AS fulfillment_line_pk,
        order_id,
        try_to_number(order_line_id) as order_line_id,
        fulfillment_pk,
        release_id
    FROM source
)

SELECT 
    *
FROM renamed

