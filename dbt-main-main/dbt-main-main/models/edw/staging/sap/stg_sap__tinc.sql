WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 'tinc_v')) }}
    FROM {{ source('sap', 'tinc_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'inco1']) }} AS pk,
        mandt AS client_id,
        inco1 AS incoterms,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
