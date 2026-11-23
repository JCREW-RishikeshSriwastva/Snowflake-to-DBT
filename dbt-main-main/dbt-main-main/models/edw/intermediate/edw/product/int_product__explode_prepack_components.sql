{{ config(
    materialized='view'
) }}

/*
    REUSABLE PRODUCT MODEL: Prepack BOM Explosion
    
    Purpose: 
    - Generic model to explode prepack materials (ATTYP='11') into their component materials
    - Uses SAP BOM tables (MAST + STPO) to get component breakdown
    - Can be reused across multiple domains: Purchase Orders, Inventory etc
    
    Business Logic:
    - Prepacks are packages that contain multiple similar individual SKUs
    - This model tells what's inside each prepack
    - Returns component quantities and prepack totals for proration calculations
    
    Usage:
    - prepack_material_id can be used for join key to other models.
    - Use component_quantity for calculating exploded quantities
    - Use prepack_total_quantity for proration denominators
*/

--Getting all active material and their respective BOM assignments. (wihtout plant context)
WITH master_material AS (
    SELECT
        client_id,
        material_id,
        bill_of_material_id
    FROM {{ ref('stg_sap__mast') }}
    WHERE is_deleted = FALSE
),

--fetches all BOM component lines
bill_of_material AS (
    SELECT
        bill_of_material_id,
        component_material_id,
        quantity as component_quantity,
        base_uom as component_base_uom
    FROM {{ ref('stg_sap__stpo') }}
),

-- Explode prepacks into components. Basically each prepack is exploded into multiple rows - one per size
exploded AS (
    SELECT 
        mast.material_id as prepack_material_id,
        mast.bill_of_material_id,
        bom.component_material_id,
        bom.component_quantity,
        bom.component_base_uom
    FROM master_material mast
    INNER JOIN bill_of_material bom 
        ON mast.bill_of_material_id = bom.bill_of_material_id
),

-- Calculate total component quantity per prepack
prepack_totals AS (
    SELECT
        prepack_material_id,
        SUM(component_quantity) as prepack_total_quantity
    FROM exploded
    GROUP BY prepack_material_id
)

SELECT 
    exploded.prepack_material_id,
    exploded.bill_of_material_id,
    exploded.component_material_id,
    exploded.component_quantity,
    exploded.component_base_uom,
    totals.prepack_total_quantity
FROM exploded
INNER JOIN prepack_totals totals
    ON exploded.prepack_material_id = totals.prepack_material_id
