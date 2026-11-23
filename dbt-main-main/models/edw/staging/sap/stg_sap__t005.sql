WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't005_v')) }}
    FROM {{ source('sap', 't005_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'land1']) }} AS pk,
        mandt AS client_id,
        land1 AS country_code,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
