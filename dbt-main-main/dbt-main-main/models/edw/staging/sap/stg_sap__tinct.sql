WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 'tinct_v')) }}
    FROM {{ source('sap', 'tinct_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'inco1']) }} AS pk,
        mandt AS client_id,
        spras AS language_key,
        inco1 AS incoterms,
        bezei AS incoterm_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
