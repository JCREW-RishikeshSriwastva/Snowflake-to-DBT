{{
    config(
        materialized="table",
        snowflake_warehouse="DBT_DEV_S_WH" if target.name == "dev" else "DBT_S_WH"
    )
}}
WITH style_records AS (
    SELECT 
        channel_pricing_key,
        sales_organization,
        distribution_channel,
        material_id,
        pricing_reference_material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type
    FROM {{ ref("int_pricing__explode_channel_styles")}}
),

non_style_records AS (
    SELECT
        channel_pricing_key,
        sales_organization,
        distribution_channel,
        material_id,
        pricing_reference_material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type
    FROM {{ ref("int_pricing__get_channel_non_style_skus") }}
),

combined AS (
    SELECT * FROM style_records
    UNION ALL
    SELECT * FROM non_style_records
)

SELECT
    channel_pricing_key,
    sales_organization,
    distribution_channel,
    material_id,
    pricing_reference_material_id,
    material_type,
    condition_type,
    valid_from,
    valid_to,
    amount,
    currency,
    price_type,
    {{ create_pricing_hierarchy_id() }}
    FROM combined
QUALIFY ROW_NUMBER() OVER (PARTITION BY channel_pricing_key, valid_from, valid_to ORDER BY hierarchy_id ASC) = 1
