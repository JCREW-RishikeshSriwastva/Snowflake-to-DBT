WITH source AS (
    SELECT * FROM {{ source('sap', 'maw1_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'matnr']) }} AS pk,
        mandt as client_id,
        matnr as material_id,
        NULLIF(wstaw,'') as hts_code, 
        glchangetime as last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
