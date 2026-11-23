WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('src_default_ful_fulfillment', 'ful_package_detail')) }}
    FROM {{ source('src_default_ful_fulfillment', 'ful_package_detail') }}

),

renamed AS (

    SELECT
        pk AS package_detail_pk,
        packages_pk,
        item_id AS material_id,
        TO_NUMBER(quantity_qty, 38, 0) AS quantity,
        _fivetran_synced AS last_synced_at,
        _fivetran_deleted AS is_deleted
    FROM source

)

SELECT * FROM renamed
