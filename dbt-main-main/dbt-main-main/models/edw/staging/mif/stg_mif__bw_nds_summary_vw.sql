/*
Purpose: Stage inventory exposure snapshots data from MIF against JCrew's dropship partners like Nordstrom.
Source: mif.mif_mif_reporting.bw_nds_summary_vw
Grain: One row per material_id + inventory_expose_date + inventory_sub_type.
*/

WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('mif', 'bw_nds_summary_vw')) }}
    FROM {{ source('mif', 'bw_nds_summary_vw') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['sku', 'dom_inv_expose_dttm', 'inv_sub_type']) }} AS pk,
        sku AS material_id,
        COALESCE(
            TRY_TO_TIMESTAMP_NTZ(TRIM(TO_VARCHAR(dom_inv_expose_dttm)), 'YYYYMMDD HH24:MI:SS'),
            TRY_TO_TIMESTAMP_NTZ(TRIM(TO_VARCHAR(dom_inv_expose_dttm)), 'YYYYMMDD')
        ) AS inventory_expose_at,
        inv_sub_type AS inventory_sub_type,
        non_reserve_oh_u AS non_reserve_on_hand_units,
        reserve_oh_u AS reserve_on_hand_units,
        total_oh_u AS total_on_hand_units,
        _fivetran_synced AS last_synced_at
    FROM source
)

SELECT
    pk,
    material_id,
    inventory_expose_at,
    DATE(inventory_expose_at) AS inventory_expose_date,
    inventory_sub_type,
    non_reserve_on_hand_units,
    reserve_on_hand_units,
    total_on_hand_units,
    last_synced_at
FROM renamed
