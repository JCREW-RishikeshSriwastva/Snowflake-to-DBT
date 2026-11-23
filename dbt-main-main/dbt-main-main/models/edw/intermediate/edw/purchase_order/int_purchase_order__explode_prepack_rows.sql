{{ config(
    materialized='view'
) }}

/*
    PURCHASE ORDER ROW EXPLOSION: Generate Parent, Child, and Generic Rows
    
    Purpose: 
    - Creates the complete set of rows for the final PO dataset
    - Explodes prepack parents into individual component SKUs
    - Maintains prepack parent rows for aggregated metrics
    - Passes through generic (non-prepack) materials unchanged
    
    Business Logic:
    - GENERIC rows (ATTYP='02'): Pass through with row_type='GENERIC' - Original non-prepack materials
    - PARENT rows (ATTYP='11'): Create parent row with row_type='PARENT' - Prepack parent placeholder 
    - CHILD rows (exploded from prepacks): Create with row_type='CHILD' - Exploded component from prepack (sellable SKU)
    
    Grain: One row per purchase_document_id + purchase_line_item_id + material_id
           (bcoz material_id will differ for children vs parent)
*/

WITH po_lines AS (
    SELECT * FROM {{ ref('int_purchase_order__expand_line_items') }}
),

prepack_components AS (
    SELECT 
        prepack_material_id,
        component_material_id,
        component_quantity,
        prepack_total_quantity
    FROM {{ ref('int_product__explode_prepack_components') }}
),

-- Identify which PO lines are prepacks (have BOM structure)
prepack_check AS (
    SELECT DISTINCT
        prepack_material_id,
        prepack_total_quantity
    FROM prepack_components
),

-- GENERIC ROWS: Non-prepack materials (ATTYP='02')
generic_rows AS (
    SELECT
        po.purchase_document_id,
        po.purchase_line_item_id,
        po.parent_line_item_id,
        po.material_id,
        po.style_id,
        NULL as prepack_material_id,
        
        -- All organizational and header attributes
        po.company_code,
        po.document_type,
        po.document_date,
        po.vendor_id,
        po.purchasing_org,
        po.purchasing_group,
        po.season_code,
        po.season_year,
        po.procurement_type,
        po.incoterms,
        po.in_store_date,
        po.document_condition_number,
        po.pricing_method_code,
        po.foreign_trade_number,
        po.document_release_indicator,
        po.document_currency,
        po.currency_type,
        po.sourcing_type,
        
        -- Line item attributes
        po.store_number,
        po.storage_location,
        po.base_uom,
        po.net_price,
        po.price_unit,
        po.original_ship_date,
        po.revised_ship_date,
        po.estimated_goods_receipt_date,
        po.shipping_instructions,
        po.item_shipping_method,
        po.delivery_indicator,
        
        -- Quantity attributes
        po.expected_delivery_date,
        po.total_quantity,
        po.total_quantity_received,
        po.total_quantity_issued,
        po.remaining_quantity,
        
        -- Enrichment attributes
        po.location_key,
        po.distribution_channel,
        po.sales_organization,
        po.customer_id,
        po.secondary_vendor_id,
        po.local_currency,
        
        -- Explosion metadata
        '02' as material_category,
        'GENERIC' as row_type,
        0 as component_quantity,
        CAST(NULL AS NUMBER) as prepack_total_quantity,
        po.remaining_quantity as calculated_remaining_quantity
        
    FROM po_lines po
    WHERE po.material_category = '02'  -- Only generics
),

-- PARENT ROWS: Prepack parent placeholder (ATTYP='11')
parent_rows AS (
    SELECT
        po.purchase_document_id,
        po.purchase_line_item_id,
        po.parent_line_item_id,
        po.material_id,
        po.style_id,
        po.material_id as prepack_material_id,  -- Parent's material_id is the prepack_material_id
        
        -- All organizational and header attributes
        po.company_code,
        po.document_type,
        po.document_date,
        po.vendor_id,
        po.purchasing_org,
        po.purchasing_group,
        po.season_code,
        po.season_year,
        po.procurement_type,
        po.incoterms,
        po.in_store_date,
        po.document_condition_number,
        po.pricing_method_code,
        po.foreign_trade_number,
        po.document_release_indicator,
        po.document_currency,
        po.currency_type,
        po.sourcing_type,
        
        -- Line item attributes
        po.store_number,
        po.storage_location,
        po.base_uom,
        po.net_price,
        po.price_unit,
        po.original_ship_date,
        po.revised_ship_date,
        po.estimated_goods_receipt_date,
        po.shipping_instructions,
        po.item_shipping_method,
        po.delivery_indicator,
        
        -- Quantity attributes
        po.expected_delivery_date,
        po.total_quantity,
        po.total_quantity_received,
        po.total_quantity_issued,
        po.remaining_quantity,
        
        -- Enrichment attributes
        po.location_key,
        po.distribution_channel,
        po.sales_organization,
        po.customer_id,
        po.secondary_vendor_id,
        po.local_currency,
        
        -- Explosion metadata
        '11' as material_category,
        'PARENT' as row_type,
        0 as component_quantity,
        pp.prepack_total_quantity,
        po.remaining_quantity as calculated_remaining_quantity  -- Prepack count from EKET
        
    FROM po_lines po
    INNER JOIN prepack_check pp
        ON po.material_id = pp.prepack_material_id
    WHERE po.material_category = '11'  -- Only prepacks
),

-- CHILD ROWS: Exploded components from prepacks
child_rows AS (
    SELECT
        po.purchase_document_id,
        po.purchase_line_item_id,
        po.parent_line_item_id,
        bom.component_material_id as material_id,  -- Child material, not parent
        LEFT(bom.component_material_id, 5) as style_id,
        po.material_id as prepack_material_id,  -- Reference to parent
        
        -- All organizational and header attributes (inherited from parent)
        po.company_code,
        po.document_type,
        po.document_date,
        po.vendor_id,
        po.purchasing_org,
        po.purchasing_group,
        po.season_code,
        po.season_year,
        po.procurement_type,
        po.incoterms,
        po.in_store_date,
        po.document_condition_number,
        po.pricing_method_code,
        po.foreign_trade_number,
        po.document_release_indicator,
        po.document_currency,
        po.currency_type,
        po.sourcing_type,
        
        -- Line item attributes (inherited from parent)
        po.store_number,
        po.storage_location,
        po.base_uom,
        po.net_price,  -- Will be recalculated in consolidate based on proration
        po.price_unit,
        po.original_ship_date,
        po.revised_ship_date,
        po.estimated_goods_receipt_date,
        po.shipping_instructions,
        po.item_shipping_method,
        po.delivery_indicator,
        
        -- Quantity attributes
        po.expected_delivery_date,
        po.total_quantity,
        po.total_quantity_received,
        po.total_quantity_issued,
        po.remaining_quantity,
        
        -- Enrichment attributes
        po.location_key,
        po.distribution_channel,
        po.sales_organization,
        po.customer_id,
        po.secondary_vendor_id,
        po.local_currency,
        
        -- Explosion metadata
        '02' as material_category,  -- Children become generics
        'CHILD' as row_type,
        bom.component_quantity,
        bom.prepack_total_quantity,
        -- Exploded quantity: remaining prepack count × components per prepack
        (po.remaining_quantity * bom.component_quantity) as calculated_remaining_quantity
        
    FROM po_lines po
    INNER JOIN prepack_components bom
        ON po.material_id = bom.prepack_material_id
    WHERE po.material_category = '11'  -- Only prepacks
),

-- UNION all three row types
unioned AS (
    SELECT * FROM generic_rows
    UNION ALL
    SELECT * FROM parent_rows
    UNION ALL
    SELECT * FROM child_rows
)

SELECT * FROM unioned
