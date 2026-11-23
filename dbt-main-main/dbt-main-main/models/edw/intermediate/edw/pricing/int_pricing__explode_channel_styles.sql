{{
    config(
        materialized="table",
        snowflake_warehouse="DBT_DEV_S_WH" if target.name == "dev" else "DBT_S_WH"
    )
}}
WITH a073 AS (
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
        {{ dbt_utils.star(ref('int_pricing__categorize_materials'))}}
    FROM {{ ref("int_pricing__categorize_materials")}}
),

{{ enhance_a_table(table_name='a073', is_style=true) }}

konp AS (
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

exploded AS (
    SELECT
        a073.client_id,
        a073.application_id,
        a073.sales_organization,
        a073.distribution_channel,
        mvke.material_id AS material_id,
        a073.pricing_reference_material_id,
        a073.material_type,
        a073.condition_number,
        a073.condition_type,
        a073.valid_from,
        a073.valid_to
    FROM a073_enhanced a073
    INNER JOIN mvke_enhanced mvke -- this join causes the records to expand from a single STYLE_SKU to one row for each SKU
        ON mvke.sales_organization = a073.sales_organization
        AND mvke.distribution_channel = a073.distribution_channel
        AND mvke.client_id = a073.client_id
        AND LTRIM(a073.material_id,'0') = mvke.pricing_reference_material_id
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['sales_organization','distribution_channel', 'material_id', 'exploded.condition_type']) }} AS channel_pricing_key,
    exploded.sales_organization,
    exploded.distribution_channel,
    exploded.material_id,
    exploded.pricing_reference_material_id,
    exploded.material_type,
    exploded.condition_type,
    exploded.valid_from,
    exploded.valid_to,
    konp.amount,
    konp.currency,
    'CHANNEL.STYLE_DERIVED' as price_type
FROM exploded
INNER JOIN konp -- confirmed doesn't produce any duplicates. The sequence number isn't important in the join...for now.
    ON konp.client_id = exploded.client_id
        AND konp.condition_type = exploded.condition_type
        AND konp.application_id = exploded.application_id
        AND konp.condition_number = exploded.condition_number