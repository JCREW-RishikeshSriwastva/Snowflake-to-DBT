WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't005t_v')) }}
    FROM {{ source('sap', 't005t_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'land1']) }} AS pk,
        mandt AS client_id,
        spras AS language_key,
        land1 AS country_code,
        landx AS country_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
