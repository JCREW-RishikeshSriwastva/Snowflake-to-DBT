-- Purpose: Vendor dimension table with master data from SAP
-- Grain: One row per (client_id, vendor_id) combination
-- Business Use: Primary vendor reference for procurement and purchasing analytics
-- Excludes Fivetran-deleted rows (is_deleted) at source. SAP-deleted vendors (deletion_indicator)
-- are retained and exposed; see ADR-0006 for why rows are not dropped from this dimension.

WITH lfa1 AS (
    SELECT
        vendor_id,
        client_id,
        vendor_name,
        vendor_type_code,
        address_number,
        is_vendor_blocked,
        deletion_indicator,
        created_at
    FROM {{ ref('stg_sap__lfa1') }}
    WHERE is_deleted = FALSE
),

adrc AS (
    SELECT
        address_number,
        street,
        city,
        postal_code,
        country_code,
        telephone_number
    FROM {{ ref('stg_sap__adrc') }}
)

SELECT
    -- PRIMARY KEYS & IDENTIFIERS
    {{ dbt_utils.generate_surrogate_key(['lfa1.client_id','lfa1.vendor_id']) }} as vendor_key,
    lfa1.client_id,
    lfa1.vendor_id,
    
    -- VENDOR ATTRIBUTES
    lfa1.vendor_name,
    lfa1.vendor_type_code,
    
    -- ADDRESS INFORMATION
    lfa1.address_number,
    adrc.street,
    adrc.city,
    adrc.postal_code,
    adrc.country_code,
    
    -- CONTACT INFORMATION
    adrc.telephone_number,
    
    -- STATUS FLAGS
    lfa1.is_vendor_blocked,
    lfa1.deletion_indicator,
    
    -- AUDIT FIELDS
    lfa1.created_at

FROM lfa1
LEFT JOIN adrc
    ON lfa1.address_number = adrc.address_number
