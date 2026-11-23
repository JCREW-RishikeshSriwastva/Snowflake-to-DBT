WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't6wsp_v')) }}
    FROM {{ source('sap', 't6wsp_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'saiso']) }} AS pk,
        mandt AS client_id,
        saiso AS season_code,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
