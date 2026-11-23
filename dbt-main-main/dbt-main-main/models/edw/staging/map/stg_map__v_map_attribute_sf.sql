/* TECHNICAL DEBT NOTE:
# 
# Current Approach:
# - We are staging the Snowflake view 'v_map_attributes_sf' directly as a table materialization
# - The view logic (combining JCrew/Factory/Madewell brands with MAP attribute lookups) lives in Snowflake
#
# Reasons for Current Approach:
# - Priority to quickly integrate MAP attributes as they are into dim_product for now.
# - Reduced complexity and faster implementation vs staging 40+ individual MAP base tables
# - View already existed in Snowflake with proven logic and all necessary transformations
#
# Future Enhancement (Technical Debt to Address):
# - Stage individual MAP base tables, especially for Madewell (MWBEMD, MWBPA, MWBMD, MBE, mapstyle etc) as staging models
# - Recreate the view logic within dbt as an intermediate model (view materialization) to better align 
    with dbt best practice of staging raw sources and doing business transformations in int layer.
#
# Timeline: Revisit when MAP integration is stable and business priorities allow refactoring
            JIRA: DA-3863
*/

{{
    config(
        materialized='table',
        cluster_by=['style_key', 'color_key']
    )
}}

-- Purpose: Stage the consolidated MAP attributes view from Snowflake
-- Source: map.map_dbo.v_map_attributes_sf
-- Grain: Style + Color level (can have multiple rows per key due to working set/period variations)

WITH source AS (

    SELECT * FROM {{ source('map', 'v_map_attributes_sf') }}

),

renamed AS (

    SELECT
        -- Primary Keys
        StyleKey AS style_key,
        ColorKey AS color_key,
        
        -- PLM Fields
        PLMProductNumber AS plm_product_number,
        PLMProductDescription AS plm_product_description,
        PLMColorwayNumber AS plm_color_way_number,
        PLMColorwayDescription AS plm_colorway_description,
        
        -- Style Attributes
        BaseStyle AS base_style,
        BaseStyledesc AS base_style_desc,
        BoyGirl AS boy_girl,
        Detail AS detail,
        Pattern AS pattern,
        Silhouette AS silhouette,
        
        -- Fabric & Construction
        FabricMain AS fabric_main,
        FabricSpecific AS fabric_specific,
        Construction AS construction,
        Stretch AS stretch,
        
        -- Fit Attributes
        MerchFit AS merchfit,
        NecklineRise AS neckline_rise,
        Waist AS waist,
        BodyLength AS body_length,
        SleeveFitBox AS sleeve_fit_box,
        Hem AS hem,
        
        -- Color Attributes
        ColorHue AS color_hue,
        ColorFamily AS color_family,
        
        -- Business Attributes
        Occasion AS occasion,
        Franchise AS franchise,
        Label AS label,
        DenimWashHeelMWGroup AS denim_wash_heel_mw_group,
        
        -- Quality & Sustainability
        Dignity AS dignity,
        Sustainability AS sustainability,
        Longevity AS longevity,
        Charitable AS charitable,
        
        -- Product Options (already decoded as Yes/No strings in view)
        GiftBoxOption AS gift_box_option,
        HemOption AS hem_option,
        KnitWovenOption AS knit_woven_option,
        
        -- Ticket Types
        RetailTicketType AS retail_ticket_type,
        FactoryTicketType AS factory_ticket_type,
        
        -- Technical Descriptions
        TechnicalDescLine1 AS technical_desc_line_1,
        TechnicalDescLine2 AS technical_desc_line_2,
        TechnicalDescLine3 AS technical_desc_line_3,
        TechnicalDescLine4 AS technical_desc_line_4,
        TechnicalDescLine5 AS technical_desc_line_5,
        
        -- Audit field for freshness monitoring
        last_synced_at
        
    FROM source

)

SELECT * FROM renamed
