WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't027b_v')) }}
    FROM {{ source('sap', 't027b_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'evers']) }} AS pk,
        mandt AS client_id,
        spras AS language_key,
        evers AS shipping_instructions,
        evtxt AS shipping_instruction_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
