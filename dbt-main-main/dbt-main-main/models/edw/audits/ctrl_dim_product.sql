/*
    Control Report: Product Dimension
    
    Purpose: Compare legacy T_PRODUCT table from EDW with new dim_product mart
    
    Notes:
    - To get detailed rows that are not aligned, take the snowflake query generated from this model
      and replace: select * from final
              with: select * from all_records where in_a = false or in_b = false order by 1
    
    - Commented fields indicate no mapping exists in new mart yet
*/

{% set old_product %}

SELECT 
    -- PRIMARY IDENTIFIERS
    material_id,
    generic_id,
    color_code,
    size_code AS size,
    material_category,
    material_category_text AS material_category_name,
    eanupc,
    
    -- DESCRIPTIONS
    UPPER(material_id_text) AS material_name,
    UPPER(generic_id_text) generic_id_name,
    color_code_text AS color_name,
    size_key_text AS size_code,
    
    -- AUDIT FIELDS
    -- TO_DATE(created_at_date::VARCHAR, 'YYYYMMDD') end as created_at_date, --bw has 20261020, mara has 2026-10-20
    --created_at_date, -- BW has invalid values like 00000000 causing mismatches for 32K; rest all matches, validated manually with formatted date.
      created_by,
    
    -- PHYSICAL ATTRIBUTES
    base_uom,
    gross_weight,
    net_weight,
    
    -- SEASON DATA
    season_code,
    season_year,
    season_year_code,
    fashion_basic_indicator,
    fashion_pyramid,
    season_code_text AS season_description,
    
    -- MATERIAL CLASSIFICATION
    material_type,
    billing_division,
    material_group,
    
    -- MERCHANDISE HIERARCHY
    division,
    division_text AS division_name,
    line,
    line_text AS line_name,
    department,
    department_text AS department_name,
    total_department,
    total_department_text AS total_department_name,
    class,
    class_text AS class_name,
    subclass,
    subclass_text AS subclass_name,
    division_group,
    division_group_text AS division_group_name,
    
    -- VENDOR INFORMATION (Optional - commented out in new mart)
    -- vendor_id,
    -- net_price,
    -- currency,
    
    -- BRAND
    brand_code,
    brand_code_text AS brand_name,
    
    -- PRODUCT DEVELOPMENT & ATTRIBUTES
    ltrim(product_development_id, 0) product_development_id, --legacy has zeroes padded  upto length of 10 for numeric values
    hts_code,
    -- ltrim(cm_cdt1,'0') as base_style,
    -- cm_cdt1_txtmd,  -- No mapping in new mart
    -- cm_adt1_txtlg,  -- No mapping in new mart
       treatment,
       fabric,
    silhouette_code as silhouette,
    -- source_of_supply,
    -- is_basic,
       case when dexcl_fl = 'X' then true 
       else false end as is_direct_exclusive_style,
       factory_season,
       product_hierarchy,
       price_band_category,
       procurement_rule,
    
    -- MAP PRODUCT ATTRIBUTES
    -- detail,
    -- pattern,
    -- fabric_main,
    -- merchandise_fit,
    -- label,
    -- silhouette as silhouette_description,
    
    -- MAP COLOR ATTRIBUTES
    -- color_hue,
    -- color_family,
    
    -- MAP STYLE ATTRIBUTES
    -- occasion,
    -- franchise,
    -- hem,
    -- construction,
    -- stretch,
    
    -- MAP FIT ATTRIBUTES
    -- neckline_rise as neckrise,
    -- waist_size as waist,
    -- body_length,
    -- fashion_bucket as sleeve_fit_box,
    
    -- MAP SUSTAINABILITY & QUALITY
    --dignity, --BW has unexpected blanks
    -- sustainability,
    -- longevity,
    
    -- MAP ADDITIONAL ATTRIBUTES
    -- boygirl,
    -- plm_product_number,
    -- plm_color_way_number,
    -- denim_wash_heel_mw,
       extended_size,
    -- fr_date2,  -- No mapping in new mart
    -- fr_daten,  -- No mapping in new mart
    -- first_edition,  -- No mapping in new mart
    -- limited_edition,  -- No mapping in new mart
    -- dexcl_fl,  -- No mapping in new mart
    -- parent_style,  -- No mapping in new mart
    -- fabric_specific,
    
    -- PLM DESCRIPTIONS
    -- plm_product_description,
    --base_style_description,
    -- plm_color_way_description,
    
    -- ADDITIONAL PRODUCT ATTRIBUTES
       charitable,
    -- size_set,  -- No mapping in new mart
    --gift_box_option,
    --hem_option,
    --knit_woven_option,
    --retail_ticket_type,
    --factory_ticket_type,
    -- technical_desc_line_1,
    -- technical_desc_line_2,
    -- technical_desc_line_3,
    -- technical_desc_line_4,
    -- technical_desc_line_5
    -- web_occasion,  -- No mapping in new mart
    -- web_silhouette_3_id,  -- No mapping in new mart
    -- new_repeat  -- No mapping in new mart

FROM {{ ref('stg_edw__t_product') }}

{% endset %}

{% set new_product %}

SELECT
    -- PRIMARY IDENTIFIERS
    material_id,
    generic_id,
    color_code,
    size,
    material_category,
    material_category_name,
    eanupc,
    
    -- DESCRIPTIONS
    UPPER(material_name) material_name,
    UPPER(generic_id_name) generic_id_name,
    color_name,
    size_code,
    
    -- AUDIT FIELDS
    --created_at_date,
      created_by,

    
    -- PHYSICAL ATTRIBUTES
    base_uom,
    gross_weight,
    net_weight,
    
    -- SEASON DATA
    season_code,
    season_year,
    season_year_code,
    fashion_basic_indicator,
    fashion_pyramid,
    season_description,
    
    -- MATERIAL CLASSIFICATION
    material_type,
    product_division,
    material_group_code AS material_group,
    
    -- MERCHANDISE HIERARCHY
    division,
    division_name,
    line,
    line_name,
    department,
    department_name,
    total_department,
    total_department_name,
    class,
    class_name,
    subclass,
    subclass_name,
    division_group,
    division_group_name,
    
    -- VENDOR INFORMATION (Optional - commented out)
    -- vendor_id,
    -- net_price,
    -- currency,
    
    -- BRAND
    brand_code,
    brand_name,
    
    -- PRODUCT DEVELOPMENT & ATTRIBUTES
    product_development_id,
    hts_code,
    --ltrim(base_style, '0') base_style,
       treatment,
       fabric,
       silhouette, 
    -- source_of_supply,
    -- is_basic,
       COALESCE(is_direct_exclusive_style, 'false') AS is_direct_exclusive_style,
        season_factory AS factory_season,
        product_hierarchy,
        price_band_category,
        procurement_rule,
    
    -- MAP PRODUCT ATTRIBUTES
    -- detail,
    -- pattern,
    -- fabric_main,
    -- merchandise_fit,
    -- label,
    -- silhouette_description,
    
    -- MAP COLOR ATTRIBUTES
    -- color_hue,
    -- color_family,
    
    -- MAP STYLE ATTRIBUTES
    -- occasion,
    -- franchise,
    -- hem,
    -- construction,
    -- stretch,
    
    -- MAP FIT ATTRIBUTES
    -- neckrise,
    -- waist,
    -- body_length,
    -- sleeve_fit_box,
    
    -- MAP SUSTAINABILITY & QUALITY
    --dignity,
    -- sustainability,
    -- longevity,
    
    -- MAP ADDITIONAL ATTRIBUTES
    -- boygirl,
    -- plm_product_number,
    -- plm_color_way_number,
    -- denim_wash_heel_mw,
       extended_size,
    -- fabric_specific,
    
    -- PLM DESCRIPTIONS
    -- plm_product_description,
    -- base_style_description,
    -- plm_color_way_description,
    
    -- ADDITIONAL PRODUCT ATTRIBUTES
       charitable,
    --gift_box_option,
    --hem_option,
    --knit_woven_option,
    --retail_ticket_type,
    --factory_ticket_type,
    -- technical_desc_line_1,
    -- technical_desc_line_2,
    -- technical_desc_line_3,
    -- technical_desc_line_4,
    -- technical_desc_line_5

FROM {{ ref('dim_product') }}

{% endset %}


{{ 
    audit_helper.compare_queries(
        a_query=old_product,
        b_query=new_product,
        primary_key = "material_id",
        summarize = true
    )
}}
