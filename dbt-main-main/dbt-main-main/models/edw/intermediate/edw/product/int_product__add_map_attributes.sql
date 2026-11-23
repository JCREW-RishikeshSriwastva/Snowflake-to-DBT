{{ 
    config(
        materialized='view'
    )
}}
-- Purpose: Add MAP (Merchandise Attribute Planning) attributes to product records

-- IMPORTANT NOTE ON MAP GRAIN:
-- MAP tables contain style+color level attributes, NOT SKU-level attributes
-- Join pattern: style_material_id + color_code
-- Result: MAP attributes are duplicated across all SKUs (sizes) of same style+color
-- This is EXPECTED and CORRECT behavior
--
-- Example:
--   Style "12345" Color "Navy" in MAP has detail="Button front"
--   All SKUs (12345NS, 12345NM, 12345NL, 12345NXL) inherit detail="Button front"
-- ============================================

WITH base AS (
    SELECT
        -- All fields from upstream model
        {{ dbt_utils.star(from=ref('int_product__add_descriptions')) }}
    FROM {{ ref('int_product__add_descriptions') }}

),

--get style level fields directly from stg_map__mapstyle

style_level as(
    SELECT
        distinct style_code,
        MAX(style_description) style_description,
        MAX(gift_box_option_code) gift_box_option_code,
        MAX(knit_woven_option_code) knit_woven_option_code,
        MAX(retail_ticket_type) retail_ticket_type,
        MAX(factory_ticket_type) factory_ticket_type,
        MAX(technical_desc_line_1) technical_desc_line_1,
        MAX(technical_desc_line_2) technical_desc_line_2,
        MAX(technical_desc_line_3) technical_desc_line_3,
        MAX(technical_desc_line_4) technical_desc_line_4,
        MAX(technical_desc_line_5) technical_desc_line_5    
        
    FROM {{ ref('stg_map__mapstyle') }}
    GROUP BY style_code
),

-- MAP JC/MW Attributes (Style + Color Level)
-- Source: stg_map__v_map_attribute_sf
-- Grain: Multiple rows per style+color exist (working set/period variations)

map_jc_mw_attributes AS (
    SELECT
        style_key,
        color_key,
        
        ANY_VALUE(plm_product_number) AS plm_product_number,
        ANY_VALUE(plm_product_description) AS plm_product_description,
        ANY_VALUE(plm_color_way_number) AS plm_color_way_number,
        ANY_VALUE(plm_colorway_description) AS plm_colorway_description,
        ANY_VALUE(boy_girl) AS boygirl,
        ANY_VALUE(detail) AS detail,
        ANY_VALUE(pattern) AS pattern,
        ANY_VALUE(fabric_main) AS fabric_main,
        ANY_VALUE(merchfit) AS merchandise_fit,
        ANY_VALUE(label) AS label,
        ANY_VALUE(silhouette) AS silhouette_description,
        ANY_VALUE(color_hue) AS color_hue,
        ANY_VALUE(color_family) AS color_family,
        ANY_VALUE(occasion) AS occasion,
        ANY_VALUE(franchise) AS franchise,
        ANY_VALUE(hem) AS hem,
        ANY_VALUE(construction) AS construction,
        ANY_VALUE(stretch) AS stretch,
        ANY_VALUE(neckline_rise) AS neckrise,
        ANY_VALUE(waist) AS waist,
        ANY_VALUE(dignity) AS dignity,
        ANY_VALUE(sustainability) AS sustainability,
        ANY_VALUE(longevity) AS longevity,
        ANY_VALUE(body_length) AS body_length,
        ANY_VALUE(denim_wash_heel_mw_group) AS denim_wash_heel_mw,
        ANY_VALUE(fabric_specific) AS fabric_specific,
        ANY_VALUE(sleeve_fit_box) AS sleeve_fit_box,
        ANY_VALUE(charitable) AS charitable,
        ANY_VALUE(base_style) AS base_style,
        ANY_VALUE(base_style_desc) AS base_style_description,
        ANY_VALUE(gift_box_option) AS gift_box_option,
        ANY_VALUE(hem_option) AS hem_option,
        ANY_VALUE(knit_woven_option) AS knit_woven_option,
        ANY_VALUE(retail_ticket_type) AS retail_ticket_type,
        ANY_VALUE(factory_ticket_type) AS factory_ticket_type,
        ANY_VALUE(technical_desc_line_1) AS technical_desc_line_1,
        ANY_VALUE(technical_desc_line_2) AS technical_desc_line_2,
        ANY_VALUE(technical_desc_line_3) AS technical_desc_line_3,
        ANY_VALUE(technical_desc_line_4) AS technical_desc_line_4,
        ANY_VALUE(technical_desc_line_5) AS technical_desc_line_5
    FROM {{ ref('stg_map__v_map_attribute_sf') }}
    GROUP BY style_key, color_key
)

SELECT
    -- ALL BASE FIELDS (from int_product__add_descriptions)
    base.material_id,
    base.material_category,
    base.material_category_name,
    base.style_material_id,
    base.eanupc,
    base.generic_id,
    base.material_name,
    base.generic_id_name,
    base.color_code,
    base.color_name,
    base.size,
    base.size_code,
    base.material_type,
    base.material_type_description,
    base.material_group_code,
    base.product_division,
    base.product_hierarchy,
    base.division,
    base.division_name,
    base.line,
    base.line_name,
    base.department,
    base.department_name,
    base.total_department,
    base.total_department_name,
    base.class,
    base.class_name,
    base.subclass,
    base.subclass_name,
    base.division_group,
    base.division_group_name,
    base.season_code,
    base.season_description,
    base.season_year,
    base.season_year_code,
    base.fashion_basic_indicator,
    base.fashion_pyramid,
    base.base_uom,
    base.gross_weight,
    base.net_weight,
    base.weight_unit,
    base.product_development_id,
    base.treatment,
    base.fabric,
    base.silhouette,
    base.source_of_supply,
    base.procurement_rule,
    base.price_band_category,
    base.is_basic,
    base.is_direct_exclusive_style,
    base.season_factory,
    base.extended_size,
    base.hts_code,
    base.brand_code,
    base.brand_name,
    base.created_at_date,
    base.created_by,
    base.last_synced_at,
    
    -- MAP JC/MW ATTRIBUTES (Style + Color Level)
    -- PLM Fields
    map_jc.plm_product_number,
    map_jc.plm_color_way_number,
    map_jc.plm_product_description,
    map_jc.plm_colorway_description,
    
    -- Product Attributes
    map_jc.detail,
    map_jc.pattern,
    map_jc.fabric_main,
    map_jc.merchandise_fit,
    map_jc.label,
    map_jc.silhouette_description,
    
    -- Color Attributes
    map_jc.color_hue,
    map_jc.color_family,
    
    -- Style Attributes
    map_jc.occasion,
    map_jc.franchise,
    map_jc.hem,
    map_jc.construction,
    map_jc.stretch,
    
    -- Fit Attributes
    map_jc.neckrise,
    map_jc.waist,
    map_jc.body_length,
    map_jc.sleeve_fit_box,
    
    -- Sustainability & Quality
    map_jc.dignity,
    map_jc.sustainability,
    map_jc.longevity,
    
    -- Additional Attributes
    map_jc.boygirl,
    map_jc.denim_wash_heel_mw,
    map_jc.fabric_specific,
    map_jc.charitable,
    COALESCE(map_jc.base_style, sl.style_code) AS base_style,
    COALESCE (map_jc.base_style_description, sl.style_description) AS base_style_description,
    
    -- ADDITIONAL PRODUCT ATTRIBUTES (Style + Color Level)
    COALESCE(
        map_jc.gift_box_option,
        DECODE(sl.gift_box_option_code, 'Y', 'Yes', 'N', 'No')
    ) AS gift_box_option,
    map_jc.hem_option,
    COALESCE(
        map_jc.knit_woven_option,
        DECODE(sl.knit_woven_option_code, 'Y', 'Yes', 'N', 'No')
    ) AS knit_woven_option,

    COALESCE(map_jc.retail_ticket_type, sl.retail_ticket_type) AS retail_ticket_type,
    COALESCE(map_jc.factory_ticket_type, sl.factory_ticket_type) AS factory_ticket_type,
    COALESCE(map_jc.technical_desc_line_1, sl.technical_desc_line_1) AS technical_desc_line_1,
    COALESCE(map_jc.technical_desc_line_2, sl.technical_desc_line_2) AS technical_desc_line_2,
    COALESCE(map_jc.technical_desc_line_3, sl.technical_desc_line_3) AS technical_desc_line_3,
    COALESCE(map_jc.technical_desc_line_4, sl.technical_desc_line_4) AS technical_desc_line_4,
    COALESCE(map_jc.technical_desc_line_5, sl.technical_desc_line_5) AS technical_desc_line_5

FROM base
-- Join MAP attributes on style + color (NOT on material_id/SKU)
-- MAP attributes will be duplicated across all sizes of the same style+color
LEFT JOIN map_jc_mw_attributes AS map_jc
    ON base.style_material_id = map_jc.style_key
    AND base.color_code = map_jc.color_key
LEFT JOIN style_level sl 
    ON base.style_material_id = sl.style_code
