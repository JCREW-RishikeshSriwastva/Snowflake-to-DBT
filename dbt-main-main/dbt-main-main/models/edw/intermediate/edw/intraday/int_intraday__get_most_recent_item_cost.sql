{{
    config(
        materialized="table",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH mbew_extended AS (
    SELECT
        material_id,
        store_number,
        eanupc_padded,
        unit_cost
    FROM {{ ref('int_pricing__extend_mbew_attributes') }}
    WHERE eanupc_padded IS NOT NULL
),

sale_line_item AS (
    SELECT DISTINCT
        item_id,
        CAST(store_number as varchar) AS store_number
    FROM {{ ref("stg_posp__trl_sale_lineitm") }}
),

only_pos_items AS (
    SELECT
        mbew.material_id,
        mbew.store_number,
        pos.item_id,
        mbew.unit_cost
    FROM sale_line_item pos -- material_id, store_number grain
    INNER JOIN mbew_extended mbew
        ON pos.item_id = mbew.eanupc_padded
            AND pos.store_number = mbew.store_number
)

SELECT 
    material_id,
    store_number,
    item_id,
    unit_cost,
    CURRENT_TIMESTAMP() as updated_at
FROM only_pos_items
