{{ 
    config(
        materialized='view'
    )
}}
-- Purpose: Enrich base product data with text descriptions and human-readable labels
-- Grain: One row per material_id (inherits from int_product__extend_mara)

WITH base AS (
    SELECT
        -- Primary Keys & Identifiers
        material_id,
        material_category,
        style_material_id,
        eanupc,
        RIGHT(generic_id, 5) AS generic_id, --doing here instead of extend_mara to make join on generic_id work there.
        
        -- Descriptions (from base model)
        material_name,
        generic_id_name,
        
        -- Product Attributes
        color_code,
        size,
        
        -- Material Classification
        material_type,
        material_group_code,
        product_division,
        product_hierarchy,
        
        -- Merchandise Hierarchy (derived)
        division,
        line,
        department,
        total_department,
        class,
        subclass,
        
        -- Season Data
        season_code,
        season_year,
        season_year_code,
        fashion_basic_indicator,
        fashion_pyramid,
        base_uom,
        gross_weight,
        net_weight,
        weight_unit,
        
        -- Product Development & Attributes
        product_development_id,
        treatment,
        fabric,
        silhouette,
        
        -- Source & Procurement
        source_of_supply,
        procurement_rule,
        price_band_category,
        
        -- Flags & Indicators
        is_basic,
        season_factory,
        extended_size,
        
        -- Additional Fields
        hts_code,
        brand_code,
        brand_name,
        
        -- Audit Fields
        created_at_date,
        created_by,
        last_synced_at
        
    FROM {{ ref('int_product__extend_mara') }}
),

season_text AS (
    SELECT
        season_code,
        season_description
    FROM {{ ref('stg_sap__t6wst') }}
    WHERE language_key = 'E'
),

material_category_text AS (
    SELECT
        language_specific_value AS material_category_code,
        value_description AS material_category_name
    FROM {{ ref('stg_sap__dd07t') }}
    WHERE domain_name = 'ATTYP'
      AND language_key = 'E'
),

color_text AS (
    SELECT
        color_key,
        color_name
    FROM {{ ref('stg_sap__jcrew_zdclrcd') }}
    WHERE is_deleted = FALSE
),

size_text AS (
    SELECT
        size,
        size_code
    FROM {{ ref('size_code_mapping') }}
),

material_classification_text AS (
    SELECT 
        s.internal_class_id,
        k.class_id,
        s.characteristic_value
    FROM {{ ref('stg_sap__swor') }} s
    JOIN {{ ref('stg_sap__klah') }} k 
        ON s.internal_class_id = k.internal_class_id
    WHERE s.characteristic_position = 1
      AND s.language_key = 'E'
),

total_department_text AS (
    SELECT
        total_department_id,
        total_department_name
    FROM {{ ref('total_department') }}
    WHERE language_key = 'E'
),

division_group_mapping AS (
    SELECT
        division,
        division_group,
        division_group_name
    FROM {{ ref('division_group_conversion') }}
),

direct_exclusive_flag AS (
    SELECT
        style_id,
        is_direct_exclusive_style
    FROM {{ ref('direct_exclusive_style') }}
),

material_type_text AS (
    SELECT
        material_type,
        material_type_description
    FROM {{ ref('stg_sap__t134t') }}
    WHERE language_key = 'E'
      AND is_deleted = FALSE
)

SELECT
    -- PRIMARY KEYS & IDENTIFIERS
    base.material_id,
    base.material_category,
    mat_cat_txt.material_category_name,
    base.style_material_id,
    base.eanupc,
    base.generic_id,

    -- DESCRIPTIONS
    base.material_name,
    base.generic_id_name,
    
    -- PRODUCT ATTRIBUTES
    base.color_code,
    color_txt.color_name,
    size_txt.size,
    size_txt.size_code,
    
    -- MATERIAL CLASSIFICATION
    base.material_type,
    mat_type_txt.material_type_description,
    base.material_group_code,
    base.product_division,
    base.product_hierarchy,
    
    -- MERCHANDISE HIERARCHY
    -- Codes
    base.division,
    base.line,
    base.department,
    base.total_department,
    base.class,
    base.subclass,
    
    -- Texts  
    division_txt.characteristic_value AS division_name,
    line_txt.characteristic_value AS line_name,
    dept_txt.characteristic_value AS department_name,
    total_dept_txt.total_department_name,
    class_txt.characteristic_value AS class_name,
    subclass_txt.characteristic_value AS subclass_name,
    
    -- Division Group
    div_grp.division_group,
    div_grp.division_group_name,
    
    -- SEASON DATA
    base.season_code,
    season_txt.season_description,
    base.season_year,
    base.season_year_code,
    base.fashion_basic_indicator,
    base.fashion_pyramid,
    base.base_uom,
    base.gross_weight,
    base.net_weight,
    base.weight_unit,
    
    -- PRODUCT DEVELOPMENT & ATTRIBUTES
    base.product_development_id,
    base.treatment,
    base.fabric,
    base.silhouette,
    
    -- SOURCE & PROCUREMENT
    base.source_of_supply,
    base.procurement_rule,
    base.price_band_category,
    
    -- FLAGS & INDICATORS
    base.is_basic,
    dir_exc_flg.is_direct_exclusive_style,
    base.season_factory,
    base.extended_size,
    
    -- ADDITIONAL FIELDS
    base.hts_code,
    base.brand_code,
    base.brand_name,
    
    -- AUDIT FIELDS
    base.created_at_date,
    base.created_by,
    base.last_synced_at

FROM base

LEFT JOIN season_text AS season_txt
    ON base.season_code = season_txt.season_code

LEFT JOIN material_category_text AS mat_cat_txt
    ON base.material_category = mat_cat_txt.material_category_code

LEFT JOIN color_text AS color_txt
    ON base.color_code = color_txt.color_key

LEFT JOIN size_text AS size_txt
    ON base.size = size_txt.size

LEFT JOIN material_classification_text AS division_txt
    ON base.division = division_txt.class_id

LEFT JOIN material_classification_text AS line_txt
    ON base.line = line_txt.class_id

LEFT JOIN material_classification_text AS dept_txt
    ON base.department = dept_txt.class_id

LEFT JOIN total_department_text AS total_dept_txt
    ON base.total_department = total_dept_txt.total_department_id

LEFT JOIN material_classification_text AS class_txt
    ON base.class = class_txt.class_id

LEFT JOIN material_classification_text AS subclass_txt
    ON base.subclass = subclass_txt.class_id

LEFT JOIN division_group_mapping AS div_grp
    ON base.division = div_grp.division

LEFT JOIN direct_exclusive_flag as dir_exc_flg 
    ON base.style_material_id = dir_exc_flg.style_id

LEFT JOIN material_type_text AS mat_type_txt
    ON base.material_type = mat_type_txt.material_type
