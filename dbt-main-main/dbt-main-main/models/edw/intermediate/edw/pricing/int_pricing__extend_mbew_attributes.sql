{{
    config(
        materialized="incremental",
        on_schema_change="sync_all_columns",
        incremental_strategy = "merge",
        unique_key="pk",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH mara AS ( -- get additional attributes from MARA, held on material_id grain
    SELECT 
        material_id,
        eanupc_padded
    FROM {{ ref("stg_sap__mara") }}
    WHERE is_deleted = False
),

mbew AS ( -- get attributes from base table. Held on material_id, store_number grain
    SELECT
        pk,
        material_id,
        store_number,
        valuation_type,
        unit_cost,
        last_synced_at
    FROM {{ ref("stg_sap__mbew_v") }}
    WHERE is_deleted = False
),

mbew_filtered AS ( -- get eanupc_padded from mara and filter out mbew records that don't exist in master data
    SELECT
        mbew.pk,
        mbew.material_id,
        mbew.store_number,
        mbew.valuation_type,
        mbew.unit_cost,
        mara.eanupc_padded,
        mbew.last_synced_at
    FROM mbew
    LEFT JOIN mara -- needs to be left join. MARA held on material_id grain
        ON mara.material_id = mbew.material_id
    WHERE mara.material_id IS NOT NULL
)

SELECT -- add in sale_line_item for intraday
    pk,
    material_id,
    store_number,
    valuation_type,
    eanupc_padded,
    unit_cost,
    last_synced_at
FROM mbew_filtered m
{% if is_incremental() %}
    WHERE last_synced_at >= (SELECT MAX(last_synced_at) FROM {{ this }} )
{% endif %}



