{{
    config(
        materialized="table",
        snowflake_warehouse="DBT_DEV_S_WH" if target.name == "dev" else "DBT_S_WH"
    )
}}
WITH konp AS (
    SELECT 
        client_id,
        condition_type,
        application_id,
        condition_number,
        rate AS amount,
        rate_unit AS currency
    FROM {{ ref("stg_sap__konp") }}
    WHERE is_deleted = False

),

a073 AS (
    SELECT 
        client_id,
        application_id,
        sales_organization,
        distribution_channel,
        material_id,
        condition_number,
        condition_type,
        sales_uom,
        valid_from,
        valid_to
    FROM {{ ref("stg_sap__a073") }}
    WHERE is_deleted = False
        AND condition_type = 'VKA0'
        AND sales_organization = 'S200'
),

mvke_enhanced AS (
    SELECT
        client_id,
        sales_organization,
        distribution_channel,
        material_id,
        pricing_reference_material_id,
        material_type
    FROM {{ ref("int_pricing__categorize_materials")}}

),

{{ enhance_a_table(table_name='a073', is_style=false) }}

combined AS (
    SELECT
        a073.sales_organization,
        a073.distribution_channel,
        a073.material_id,
        a073.pricing_reference_material_id,
        a073.material_type,
        a073.condition_type,
        a073.valid_from,
        a073.valid_to,
        konp.amount,
        konp.currency
    FROM a073_enhanced a073
    INNER JOIN konp -- confirmed doesn't produce any duplicates. The sequence number isn't important in the join...for now.
        ON konp.client_id = a073.client_id
            AND konp.condition_type = a073.condition_type
            AND konp.application_id = a073.application_id
            AND konp.condition_number = a073.condition_number
)

SELECT 
    {{ dbt_utils.generate_surrogate_key(['sales_organization','distribution_channel', 'material_id', 'condition_type']) }} AS channel_pricing_key,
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
    'CHANNEL.' || material_type AS price_type
FROM combined