WITH source AS (
    SELECT * FROM {{ source('sap', 'makt_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'matnr', 'spras']) }} AS pk,
        mandt as client_id,
        matnr AS material_id,
        spras as language_key,
        maktx as material_name
    FROM source
)

SELECT * FROM renamed_columns
