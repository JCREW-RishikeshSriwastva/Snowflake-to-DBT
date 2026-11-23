{{ 
    config(
        materialized='view'
    )
}}


-- Purpose: Extend base MARA with 1:1 SAP joins and derived fields
-- Grain: One row per material_id (MATNR) - includes SKUs, Styles, and Prepacks

WITH mara AS (
    SELECT
        -- Primary Keys & Identifiers
        material_id,
        material_category,
        style_material_id,
        parent_material_id,  -- Used in generic_id derivation
        prepack_generic_material_id,  -- Used in generic_id derivation
        eanupc,
        
        -- Product Attributes
        color_code,
        size,
        
        -- Material Classification
        material_type,
        material_group_code,
        product_division,
        product_hierarchy,
        
        -- Season Data
        season_code,
        season_year,
        
        -- Physical Attributes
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
        
        -- Audit Fields
        created_at_date,
        created_by,
        last_synced_at,
        is_deleted
        
    FROM {{ ref('stg_sap__mara') }}
    WHERE is_deleted = FALSE
),

maw1 AS (
    SELECT
        material_id,
        hts_code
    FROM {{ ref('stg_sap__maw1') }}
    WHERE is_deleted = FALSE
),

makt AS (
    SELECT
        material_id,
        material_name
    FROM {{ ref('stg_sap__makt') }}
    WHERE language_key = 'E'
),

season_master AS (
    SELECT
        season_code,
        season_group AS fashion_basic_indicator,
        fashion_pyramid
    FROM {{ ref('season_group_conversion') }}
),

brand_mapping AS (
    SELECT
        division,
        brand_code,
        brand_name
    FROM {{ ref('brand_division_mapping') }}
),

base_with_joins AS (
    SELECT
        -- PRIMARY KEYS & IDENTIFIERS
        mara.material_id,
        mara.material_category,
        mara.style_material_id,
        mara.parent_material_id,  -- Used in generic_id derivation
        mara.prepack_generic_material_id,  -- Used in generic_id derivation
        mara.eanupc,
        
        -- DESCRIPTIONS
        makt.material_name,
        
        -- PRODUCT ATTRIBUTES
        mara.color_code,
        mara.size,
        
        -- MATERIAL CLASSIFICATION
        mara.material_type,
        mara.material_group_code,
        mara.product_division,
        mara.product_hierarchy,
        
        -- SEASON DATA
        mara.season_code,
        mara.season_year,
        season_master.fashion_basic_indicator,
        season_master.fashion_pyramid,
        
        -- PHYSICAL ATTRIBUTES
        mara.base_uom,
        mara.gross_weight,
        mara.net_weight,
        mara.weight_unit,
        
        -- PRODUCT DEVELOPMENT & ATTRIBUTES
        mara.product_development_id,
        mara.treatment,
        mara.fabric,
        mara.silhouette,
        
        -- SOURCE & PROCUREMENT
        mara.source_of_supply,
        mara.procurement_rule,
        mara.price_band_category,
        
        -- FLAGS & INDICATORS
        mara.is_basic,
        mara.season_factory,
        mara.extended_size,
        
        -- HTS CODE
        maw1.hts_code,
        
        -- AUDIT FIELDS
        mara.created_at_date,
        mara.created_by,
        mara.last_synced_at
        
    FROM mara
    
    LEFT JOIN maw1
        ON mara.material_id = maw1.material_id
    
    LEFT JOIN makt
        ON mara.material_id = makt.material_id
    
    LEFT JOIN season_master
        ON mara.season_code = season_master.season_code
),

derived_fields AS (
    SELECT
        *,

        CASE
            WHEN material_category = '01' THEN material_id
            WHEN material_category = '02' THEN style_material_id
            WHEN material_category = '11' THEN prepack_generic_material_id
            ELSE style_material_id
        END AS generic_id,

        SUBSTR(material_group_code, 1, 1) AS division,
        SUBSTR(material_group_code, 1, 3) AS line,
        SUBSTR(material_group_code, 1, 5) AS department,
        SUBSTR(material_group_code, 4, 2) AS total_department,
        SUBSTR(material_group_code, 1, 7) AS class,
        material_group_code AS subclass,

        CONCAT(season_year,season_code) AS season_year_code
        
    FROM base_with_joins
)

SELECT
    -- All fields except those used only for internal calculations
    df.* EXCLUDE (parent_material_id, prepack_generic_material_id),
    
    -- BRAND MAPPING (from seed file)
    COALESCE(bm.brand_code, '00') AS brand_code,
    bm.brand_name,
    
    -- GENERIC MATERIAL DESCRIPTION
    mk.material_name AS generic_id_name

FROM derived_fields df

LEFT JOIN brand_mapping bm
    ON df.division = bm.division

LEFT JOIN makt mk
    ON df.generic_id = mk.material_id
