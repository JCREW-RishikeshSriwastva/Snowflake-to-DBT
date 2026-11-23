{{
    config(
        materialized="table",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}
WITH mvke AS (
    SELECT
        client_id,
        sales_organization,
        distribution_channel,
        material_id,
        LTRIM(pricing_reference_material_id, '0') as pricing_reference_material_id
    FROM {{ ref("stg_sap__mvke")}}
    WHERE is_deleted = False 
),

mvke_filtered AS (
    SELECT
        a.client_id,
        a.sales_organization,
        a.distribution_channel,
        a.material_id,
        a.pricing_reference_material_id,
        CASE
            WHEN b.pricing_reference_material_id IS NOT NULL AND a.pricing_reference_material_id IS NULL THEN 'STYLE_SKU'
            WHEN b.pricing_reference_material_id IS NULL AND a.pricing_reference_material_id IS NOT NULL THEN 'ATTACHED_SKU'
            WHEN b.pricing_reference_material_id IS NULL AND a.pricing_reference_material_id IS NULL THEN 'DETATCHED_SKU'
            ELSE 'DOUBLE_HIERARCHY_SKU' -- these shouldn't exist!
        END AS material_type
    FROM mvke a
    LEFT JOIN mvke b
        ON a.client_id = b.client_id
        AND a.sales_organization = b.sales_organization
        AND a.distribution_channel = b.distribution_channel
        AND LTRIM(a.material_id,'0') = LTRIM(b.pricing_reference_material_id,'0')
    GROUP BY ALL


)
SELECT
    *
FROM mvke_filtered

