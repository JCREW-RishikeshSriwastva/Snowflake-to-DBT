{{ config(
    materialized='table'
) }}

/*
    PURCHASE ORDER BASE MODEL: Denormalize Header and Line PO and enrich with additional info
    like store, quantity, secondary vendor etc.
    
    Purpose: 
    - Combines PO header (EKKO), line items (EKPO), and schedule lines (EKET)
    - Enriches with store, agent and company attributes
    - Creates the base dataset for all downstream PO models
    
    Business Logic:
    - Aggregates EKET schedule lines to get remaining quantities
    - Joins header and line attributes
    - Adds derived fields (sourcing_type, currency_type)
    - Filters for valid document types and non-deleted records
    
    Grain: One row per purchase_document_id + purchase_line_item_id
*/

WITH po_header AS (
    SELECT 
        purchase_document_id,
        company_code,
        document_type,
        document_date,
        vendor_id,
        purchasing_org,
        purchasing_group,
        season_code,
        season_year,
        procurement_type,
        incoterms,
        in_store_date,
        document_condition_number,
        pricing_method_code,
        foreign_trade_number,
        currency,
        document_release_indicator
    FROM {{ ref('stg_sap__ekko') }}
    WHERE document_type LIKE ANY ('ZB%', 'ZW%') -- Legacy BW filter for PO document types
),

po_line AS (
    SELECT 
        purchase_document_id,
        purchase_line_item_id,
        parent_line_item_id,
        material_id,
        style_id,
        store_number,
        storage_location,
        base_uom,
        net_price,
        price_unit,
        original_ship_date,
        revised_ship_date,
        estimated_goods_receipt_date,
        shipping_instructions,
        item_shipping_method,
        material_category,
        delete_flag,
        is_deleted,
        delivery_indicator
    FROM {{ ref('stg_sap__ekpo') }}
    WHERE delete_flag = FALSE
        AND is_deleted = FALSE
),

-- Aggregate schedule lines for remaining quantities
schedule_lines AS (
    SELECT 
        purchase_document_id,
        purchase_line_item_id,
        expected_delivery_date,
        quantity,
        quantity_received,
        quantity_issued
    FROM {{ ref('stg_sap__eket') }}
    WHERE expected_delivery_date < DATEADD(year, 4, CURRENT_DATE())   -- Filter out far-future dates
),

aggregated_schedule AS (
    SELECT
        purchase_document_id,
        purchase_line_item_id,
        MAX(expected_delivery_date) as expected_delivery_date,
        SUM(quantity) as total_quantity,
        SUM(quantity_received) as total_quantity_received,
        SUM(quantity_issued) as total_quantity_issued,
        SUM(quantity - quantity_received) as remaining_quantity
    FROM schedule_lines
    GROUP BY purchase_document_id, purchase_line_item_id
),

stores AS (
    SELECT 
        location_key,
        store_number,
        distribution_channel,
        sales_org,
        customer_id
    FROM {{ ref('store') }}
),

agents AS (
    SELECT 
        purchase_document_id,
        secondary_vendor_id
    FROM {{ ref('stg_sap__ekpa') }}
    WHERE partner_function = 'ZG'
),

company_codes AS (
    SELECT 
        company_code,
        currency as local_currency
    FROM {{ ref('stg_sap__t001') }}
)

SELECT
    -- IDENTIFIERS
    h.purchase_document_id,
    l.purchase_line_item_id,
    l.parent_line_item_id,
    l.material_id,
    l.style_id,
    
    -- HEADER ATTRIBUTES
    h.company_code,
    h.document_type,
    h.document_date,
    h.vendor_id,
    h.purchasing_org,
    h.purchasing_group,
    h.season_code,
    h.season_year,
    h.procurement_type,
    h.incoterms,
    h.in_store_date,
    h.document_condition_number,
    h.pricing_method_code,
    h.foreign_trade_number,
    h.document_release_indicator,
    
    -- CURRENCY ATTRIBUTES
    h.currency as document_currency,
    
    -- Currency type logic
    CASE 
        WHEN h.currency <> 'USD' THEN '10' 
        ELSE '20' 
    END as currency_type,
    
    -- Import/Domestic indicator
    CASE 
        WHEN h.pricing_method_code = 'ZDRMIS' THEN 'DO'
        ELSE 'IM'
    END as sourcing_type,
    
    -- LINE ITEM ATTRIBUTES
    l.store_number,
    l.storage_location,
    l.base_uom,
    ABS(l.net_price) as net_price,
    l.price_unit,
    l.original_ship_date,
    l.revised_ship_date,
    l.estimated_goods_receipt_date,
    l.shipping_instructions,
    l.item_shipping_method,
    l.material_category,
    l.delivery_indicator,
    
    -- SCHEDULE LINE ATTRIBUTES (EKET)
    eket.expected_delivery_date,
    eket.total_quantity,
    eket.total_quantity_received,
    eket.total_quantity_issued,
    eket.remaining_quantity,
    
    -- STORE ATTRIBUTES
    store.location_key,
    store.distribution_channel,
    store.sales_org as sales_organization,
    store.customer_id,
    
    -- AGENT ATTRIBUTES
    agent.secondary_vendor_id,
    
    -- COMPANY ATTRIBUTES
    cc.local_currency

FROM po_header h
INNER JOIN po_line l 
    ON h.purchase_document_id = l.purchase_document_id
INNER JOIN aggregated_schedule eket
    ON l.purchase_document_id = eket.purchase_document_id
    AND l.purchase_line_item_id = eket.purchase_line_item_id
LEFT JOIN stores store 
    ON l.store_number = store.store_number
LEFT JOIN agents agent 
    ON h.purchase_document_id = agent.purchase_document_id
LEFT JOIN company_codes cc 
    ON h.company_code = cc.company_code
