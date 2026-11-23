-- T16FE is the purchasing-document release-indicator text table (FRGKE / FRGET).
-- Do not substitute T16FH (release-group texts).

WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't16fe_v')) }}
    FROM {{ source('sap', 't16fe_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'frgke']) }} AS pk,
        mandt AS client_id,
        spras AS language_key,
        frgke AS release_indicator,
        frget AS release_indicator_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
