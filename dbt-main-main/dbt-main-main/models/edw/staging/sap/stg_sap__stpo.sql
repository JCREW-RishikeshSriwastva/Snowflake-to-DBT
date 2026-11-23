WITH source AS (
    SELECT * FROM {{ source('sap', 'stpo_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'stlty', 'stlnr', 'stlkn', 'stpoz']) }} AS pk,
        mandt AS client_id,
        stlty AS bill_of_material_category,
        stlnr AS bill_of_material_id,
        stlkn AS bill_of_material_item_node_number,
        stpoz AS bill_of_material_line_item_id,
        idnrk AS component_material_id,
        menge AS quantity,
        meins AS base_uom,
        {{ general_indicator_flag('lkenz') }} AS deletion_indicator,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
