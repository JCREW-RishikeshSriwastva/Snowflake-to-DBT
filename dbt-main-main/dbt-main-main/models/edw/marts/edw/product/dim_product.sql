-- Purpose: Analytics-ready product dimension table
-- Grain: One row per material_id (SKU level) - includes SKUs, Styles, and Prepacks
-- Business Use: Primary product reference for all sales, inventory and merchandising analytics
--
-- DATA SOURCES:
-- - SAP ECC: Core product master data (MARA, MAKT, MAW1, etc.)
-- - MAP System: Merchandise attribute planning data (style+color level attributes)
--
-- GRAIN NOTES:
-- - Table grain: pk (for SCD type 2) based upon material_id (SKU level)
-- - MAP attributes grain: style+color level (duplicated across sizes)
-- - All sizes of same style+color share the same MAP attributes

WITH product_base AS (
   SELECT 
        {{ dbt_utils.star(from=ref('int_product__add_map_attributes')) }}
   FROM {{ ref('int_product__add_map_attributes') }}
)

SELECT
    -- PRIMARY KEYS & IDENTIFIERS
    {{dbt_utils.generate_surrogate_key(['product_base.material_id']) }} as product_key,
    product_base.material_id,
    product_base.generic_id,
    product_base.eanupc,
    product_base.style_material_id,
    product_base.material_category,
    
    -- DESCRIPTIONS
    product_base.material_name,
    product_base.generic_id_name,
    product_base.material_category_name,
    
    -- PRODUCT ATTRIBUTES
    product_base.color_code,
    product_base.color_name,
    product_base.size,
    product_base.size_code,

    -- BRAND
    product_base.brand_code,
    product_base.brand_name,
    
    -- MATERIAL CLASSIFICATION
    product_base.material_type,
    product_base.material_type_description,
    product_base.material_group_code,
    product_base.product_division,
    product_base.product_hierarchy,
    
    -- MERCHANDISE HIERARCHY (SAP)
    
    product_base.division_group,
    product_base.division_group_name,
    product_base.division,
    product_base.division_name,
    product_base.total_department,
    product_base.total_department_name,   
    product_base.line,
    product_base.line_name,
    product_base.department,
    product_base.department_name,
    product_base.class,
    product_base.class_name,
    product_base.subclass,
    product_base.subclass_name,
    
    -- SEASON DATA
    product_base.season_code,
    product_base.season_description,
    product_base.season_year,
    product_base.season_year_code,
    product_base.fashion_basic_indicator,
    product_base.fashion_pyramid,
    
    -- PHYSICAL ATTRIBUTES
    product_base.base_uom,
    product_base.gross_weight,
    product_base.net_weight,
    product_base.weight_unit,
    
    -- PRODUCT DEVELOPMENT & ATTRIBUTES (SAP)
    product_base.product_development_id,
    product_base.treatment,
    product_base.fabric,
    product_base.silhouette_description,
    
    -- SOURCE & PROCUREMENT
    product_base.source_of_supply,
    product_base.procurement_rule,
    product_base.price_band_category,
    product_base.hts_code,
    
    -- FLAGS & INDICATORS
    product_base.is_basic,
    product_base.is_direct_exclusive_style,
    product_base.season_factory,
    product_base.extended_size,
    
    -- MAP PLM FIELDS
    product_base.plm_product_number,
    product_base.plm_product_description,
    product_base.plm_color_way_number,
    product_base.plm_colorway_description,
    product_base.base_style,
    product_base.base_style_description,
    
    -- MAP PRODUCT ATTRIBUTES
    product_base.detail,
    product_base.pattern,
    product_base.fabric_main,
    product_base.merchandise_fit,
    product_base.label,
    product_base.silhouette,
    
    -- MAP COLOR ATTRIBUTES
    product_base.color_hue,
    product_base.color_family,
    
    -- MAP STYLE ATTRIBUTES
    product_base.occasion,
    product_base.franchise,
    product_base.hem,
    product_base.construction,
    product_base.stretch,
    
    -- MAP FIT ATTRIBUTES
    product_base.neckrise,
    product_base.waist,
    product_base.body_length,
    product_base.sleeve_fit_box,
    
    -- MAP SUSTAINABILITY & QUALITY
    product_base.dignity,
    product_base.sustainability,
    product_base.longevity,
    
    -- MAP ADDITIONAL ATTRIBUTES
    product_base.boygirl,
    product_base.denim_wash_heel_mw,
    product_base.fabric_specific,
    product_base.charitable,
    
    -- ADDITIONAL PRODUCT ATTRIBUTES
    product_base.gift_box_option,
    product_base.hem_option,
    product_base.knit_woven_option,
    product_base.retail_ticket_type,
    product_base.factory_ticket_type,
    product_base.technical_desc_line_1,
    product_base.technical_desc_line_2,
    product_base.technical_desc_line_3,
    product_base.technical_desc_line_4,
    product_base.technical_desc_line_5,
    
    -- AUDIT FIELDS
    product_base.created_at_date,
    product_base.created_by,
    product_base.last_synced_at,
    CURRENT_TIMESTAMP() AS updated_at

FROM product_base
