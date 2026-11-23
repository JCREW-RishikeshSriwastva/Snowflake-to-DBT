WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('src_default_ful_fulfillment', 'ful_packages')) }}
    FROM {{ source('src_default_ful_fulfillment', 'ful_packages') }}

),

renamed AS (

    SELECT
        pk AS packages_pk,
        fulfillment_id,
        NULLIF(TRIM(ship_from_location_id), '') AS ship_from_location_id,
        NULLIF(TRIM(ship_to_location_id), '') AS ship_to_location_id,
        package_id,
        NULLIF(TRIM(created_by), '') AS created_by,
        CAST(created_timestamp AS TIMESTAMP_NTZ) AS created_timestamp,
        TO_DATE(CONVERT_TIMEZONE('UTC', 'America/New_York', CAST(created_timestamp AS TIMESTAMP_NTZ))) AS created_date,
        NULLIF(TRIM(ext_sap_user_id), '') AS sap_user_id,
        NULLIF(TRIM(ext_document_id), '') AS ext_document_id,
        NULLIF(TRIM(tracking_number), '') AS tracking_number,
        _fivetran_synced AS last_synced_at,
        _fivetran_deleted AS is_deleted
    FROM source

)

SELECT * FROM renamed
