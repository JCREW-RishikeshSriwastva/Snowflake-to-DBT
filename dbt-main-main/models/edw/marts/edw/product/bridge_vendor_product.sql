-- Purpose: Bridge table connecting vendors to products with purchasing agreements
-- Grain: One row per INFNR + EKORG + MATNR (purchasing agreement record per org per material)
-- Business Use: Vendor-product relationships, pricing analysis, and procurement analytics
-- Excludes Fivetran-deleted rows (is_deleted) at source.
-- The vendor's own deletion_indicator (from dim_vendor) is carried through as vendor_deletion_indicator
-- rather than used to filter the join; a vendor being SAP-deleted no longer drops its agreement rows here. See ADR-0006.

WITH eina AS (
    SELECT
        agreement_record_id,
        vendor_id,
        client_id,
        material_id
    FROM {{ ref('stg_sap__eina') }}
    WHERE deletion_indicator = FALSE
        AND is_deleted = FALSE
),

eine AS (
    SELECT
        agreement_record_id,
        client_id,
        purchasing_org,
        net_price,
        price_unit,
        price_uom,
        currency,
        valid_to
    FROM {{ ref('stg_sap__eine') }}
    WHERE deletion_indicator = FALSE
        AND is_deleted = FALSE
),

dim_vendor AS (
    SELECT
        vendor_key,
        vendor_id,
        client_id,
        deletion_indicator AS vendor_deletion_indicator
    FROM {{ ref('dim_vendor') }}
),

dim_product AS (
    SELECT
        product_key,
        material_id
    FROM {{ ref('dim_product') }}
)

SELECT
    -- PRIMARY KEYS & IDENTIFIERS
    {{ dbt_utils.generate_surrogate_key(['eine.agreement_record_id', 'eine.purchasing_org', 'eina.material_id']) }} as vendor_material_key,
    
    -- FOREIGN KEYS (SURROGATE)
    dim_vendor.vendor_key,
    dim_product.product_key,
    
    -- FOREIGN KEYS (NATURAL)
    eina.vendor_id,
    eina.client_id,
    eina.material_id,

    -- VENDOR STATUS (from dim_vendor; see ADR-0006)
    dim_vendor.vendor_deletion_indicator,
    
    -- ORGANIZATIONAL ATTRIBUTES
    eine.purchasing_org,
    
    -- AGREEMENT IDENTIFIERS
    eine.agreement_record_id,
    
    -- PRICING & AGREEMENT ATTRIBUTES
    eine.net_price,
    eine.price_unit,
    eine.price_uom as uom,
    eine.currency,
    
    -- VALIDITY & TEMPORAL ATTRIBUTES
    eine.valid_to

FROM eina
JOIN eine
    ON eina.agreement_record_id = eine.agreement_record_id
    AND eina.client_id = eine.client_id
JOIN dim_vendor
    ON eina.vendor_id = dim_vendor.vendor_id
    AND eina.client_id = dim_vendor.client_id
JOIN dim_product
    ON eina.material_id = dim_product.material_id
