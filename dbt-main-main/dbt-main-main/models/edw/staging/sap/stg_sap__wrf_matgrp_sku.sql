WITH source AS (
    SELECT * FROM {{ source('sap', 'wrf_matgrp_sku_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'matnr', 'hier_id']) }} AS pk,
        mandt as client_id,
        hier_id AS hierarchy_id,
        matnr as material_id,
        node as hierarchy_node,
        date_from as valid_from,
        date_to as valid_to,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
