{{ config(
    materialized='table'
) }}

/*
    PURCHASE ORDER BASE ENRICHED: Foundation for Transaction Facts
    
    Purpose: 
    - Takes exploded PO rows and enriches with dimension attributes
    - Resolves condition RATES, base metadata and dimension keys (product_key, location_key)
    - Does NOT calculate dollar AMOUNTS (left to specialized downstream models)
    
    Business Logic:
    - GENERIC rows: Direct from PO line
    - PARENT rows: Prepack header metadata
    - CHILD rows: Inherits parent condition rates, prorates metadata
    
    Grain: One row per purchase_document_id + purchase_line_item_id + material_id + row_type
    
    Downstream Consumers:
    - int_purchase_order__consolidate (adds remaining-quantity amounts for open orders)
    - int_purchase_order__prepare_goods_receipt (adds receipt-quantity amounts per event)
*/

WITH base AS (
    SELECT 
        {{ dbt_utils.star(from=ref('int_purchase_order__explode_prepack_rows')) }}
    FROM {{ ref('int_purchase_order__explode_prepack_rows') }}
),

conditions AS (
    SELECT 
        document_condition_number,
        condition_item_number,
        misc_charge_percent,
        duty_percent,
        commission_percent,
        broker_fee_percent,
        freight_rate
    FROM {{ ref('int_purchase_order__pivot_pricing_conditions') }}
),

product AS (
    SELECT
        product_key,
        material_id,
        color_code,
        size
    FROM {{ ref('dim_product') }}
),

foreign_trade AS (
    SELECT 
        foreign_trade_number,
        foreign_trade_item_number,
        commodity_code,
        material_origin_country
    FROM {{ ref('stg_sap__eipo') }}
),

-- Load pricing data for initial price (ZOPR condition type)
po_pricing AS (
    SELECT 
        material_id,
        amount as initial_price
    FROM {{ ref('stg_edw__t_pricing') }}
    WHERE condition_type = 'ZOPR'
    AND sales_organization = 'S200'
    AND valid_to >= CURRENT_DATE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY material_id ORDER BY valid_from ASC) = 1
),

-- Calculate parent-level costs for passing rates to children
prepack_parent_costs AS (
    SELECT
        base.purchase_document_id,
        base.purchase_line_item_id,
        base.material_id as parent_material_id,
        
        -- Pass through rates for CHILD rows
        COALESCE(cond.misc_charge_percent, 0) as misc_charge_percent,
        COALESCE(cond.duty_percent, 0) as duty_percent,
        COALESCE(cond.commission_percent, 0) as commission_percent,
        COALESCE(cond.broker_fee_percent, 0) as broker_fee_percent,
        COALESCE(cond.freight_rate, 0) as freight_rate
        
    FROM base
    LEFT JOIN conditions cond 
        ON TRY_TO_NUMBER(base.document_condition_number) = cond.document_condition_number
        AND TRY_TO_NUMBER(base.purchase_line_item_id) = cond.condition_item_number
    WHERE base.row_type = 'PARENT'
),

-- Main enrichment with dimension attributes and condition rates
final_enriched AS (
    SELECT
        base.purchase_document_id,
        base.purchase_line_item_id,
        base.parent_line_item_id,
        base.material_id,
        base.prepack_material_id,
        base.document_condition_number,

        -- DIM KEYS
        p.product_key,
        base.location_key,

        -- ORGANIZATIONAL DIMENSIONS
        base.company_code,
        base.document_type,
        base.store_number,
        base.purchasing_org,
        base.purchasing_group,
        base.vendor_id,
        base.secondary_vendor_id,
        base.storage_location,
        
        -- STORE/CHANNEL ATTRIBUTES
        base.distribution_channel,
        base.sales_organization,
        base.customer_id,
        
        -- MATERIAL PROPERTIES
        base.material_category,
        p.color_code,
        p.size,
        base.base_uom,
        
        -- DATES
        base.document_date,
        base.expected_delivery_date,
        base.original_ship_date,
        base.revised_ship_date,
        base.estimated_goods_receipt_date,
        base.in_store_date,
        
        -- CURRENCY
        base.document_currency,
        base.local_currency,
        base.currency_type,
        
        -- QUANTITIES
        base.calculated_remaining_quantity,
        base.total_quantity,
        base.total_quantity_received,
        base.component_quantity,
        base.prepack_total_quantity,
        
        -- NET PRICE (not prorated for CHILD - downstream consumers handle proration based on their quantity context)
        base.net_price,
        base.price_unit,
        
        -- CONDITION RATES (% or flat rate)
        CASE 
            WHEN base.row_type = 'PARENT' THEN 0 
            WHEN base.row_type = 'CHILD' THEN COALESCE(parent_costs.misc_charge_percent, 0)
            ELSE COALESCE(cond.misc_charge_percent, 0) 
        END as misc_charge_percent,
        
        CASE 
            WHEN base.row_type = 'PARENT' THEN 0 
            WHEN base.row_type = 'CHILD' THEN COALESCE(parent_costs.duty_percent, 0)
            ELSE COALESCE(cond.duty_percent, 0) 
        END as duty_percent,
        
        CASE 
            WHEN base.row_type = 'PARENT' THEN 0 
            WHEN base.row_type = 'CHILD' THEN COALESCE(parent_costs.commission_percent, 0)
            ELSE COALESCE(cond.commission_percent, 0) 
        END as commission_percent,
        
        CASE 
            WHEN base.row_type = 'PARENT' THEN 0 
            WHEN base.row_type = 'CHILD' THEN COALESCE(parent_costs.broker_fee_percent, 0)
            ELSE COALESCE(cond.broker_fee_percent, 0) 
        END as broker_fee_percent,
        
        CASE 
            WHEN base.row_type = 'PARENT' THEN 0 
            WHEN base.row_type = 'CHILD' THEN COALESCE(parent_costs.freight_rate, 0)
            ELSE COALESCE(cond.freight_rate, 0) 
        END as freight_rate,
        
        -- PRICING ATTRIBUTES
        CASE 
            WHEN base.row_type = 'PARENT' THEN 0
            ELSE po_pricing.initial_price
        END as initial_price,
        
        -- SHIPPING & LOGISTICS
        base.shipping_instructions,
        base.item_shipping_method,
        
        -- FOREIGN TRADE
        ft_commodity.commodity_code,
        ft_country.material_origin_country,
        base.incoterms,
        
        -- INDICATORS & FLAGS
        base.delivery_indicator,
        base.sourcing_type,
        base.document_release_indicator,
        base.season_code,
        base.season_year,
        base.procurement_type,
        
        -- ROW TYPE (for downstream processing)
        base.row_type
        
    FROM base
    LEFT JOIN product p
        ON base.material_id = p.material_id
    LEFT JOIN conditions cond 
        ON TRY_TO_NUMBER(base.document_condition_number) = cond.document_condition_number
        AND TRY_TO_NUMBER(base.purchase_line_item_id) = cond.condition_item_number
    LEFT JOIN prepack_parent_costs parent_costs
        ON base.purchase_document_id = parent_costs.purchase_document_id
        AND base.purchase_line_item_id = parent_costs.purchase_line_item_id
        AND base.row_type = 'CHILD'
    LEFT JOIN foreign_trade ft_commodity
        ON base.foreign_trade_number = ft_commodity.foreign_trade_number
        AND LTRIM(base.purchase_line_item_id, '0') = LTRIM(ft_commodity.foreign_trade_item_number, '0')
    LEFT JOIN foreign_trade ft_country
        ON base.foreign_trade_number = ft_country.foreign_trade_number
        AND LTRIM(COALESCE(base.parent_line_item_id, base.purchase_line_item_id), '0') = LTRIM(ft_country.foreign_trade_item_number, '0')
    LEFT JOIN po_pricing
        ON LEFT(base.material_id, 5) = po_pricing.material_id
)

SELECT * FROM final_enriched
