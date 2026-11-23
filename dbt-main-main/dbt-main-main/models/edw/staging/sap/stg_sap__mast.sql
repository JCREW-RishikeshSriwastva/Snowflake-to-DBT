WITH source AS (
    SELECT * FROM {{ source('sap', 'mast_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'matnr', 'stlan', 'stlnr', 'stlal']) }} AS pk,
        mandt AS client_id,
        matnr AS material_id,
        stlan AS bill_of_material_usage,
        stlnr AS bill_of_material_id,
        stlal AS alternative_bill_of_material,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
