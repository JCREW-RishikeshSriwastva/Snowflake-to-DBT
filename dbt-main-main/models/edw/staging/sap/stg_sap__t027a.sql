WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't027a_v')) }}
    FROM {{ source('sap', 't027a_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'evers']) }} AS pk,
        mandt AS client_id,
        evers AS shipping_instructions,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
