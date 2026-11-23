/*
Purpose: Stage SAP material EAN/UPC identifiers.
Source: sap_ecc.prd.mean_v
Grain: One row per client_id + material_id + eanupc.
*/

WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('sap', 'mean_v')) }}
    FROM {{ source('sap', 'mean_v') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'matnr', 'ean11']) }} AS pk,
        mandt AS client_id,
        matnr AS material_id,
        ean11 AS eanupc,
        eantp AS eanupc_type,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT
    pk,
    client_id,
    material_id,
    eanupc,
    eanupc_type,
    last_synced_at,
    is_deleted
FROM renamed
