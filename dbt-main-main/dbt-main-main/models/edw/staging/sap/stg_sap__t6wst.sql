WITH source AS (
    SELECT * FROM {{ source('sap', 't6wst_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'saiso', 'spras']) }} AS pk,
        mandt as client_id,
        saiso AS season_code,
        spras as language_key,
        vtext as season_description,
    FROM source
)

SELECT * FROM renamed_columns
