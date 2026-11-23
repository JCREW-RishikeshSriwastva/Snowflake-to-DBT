{{
    config(
        materialized="table",
        snowflake_warehouse="DBT_DEV_S_WH" if target.name == "dev" else "DBT_S_WH"
    )
}}

WITH a071 AS (
    SELECT 
        client_id,
        application_id,
        sales_organization,
        distribution_channel,
        store_number,
        material_id,
        condition_number,
        condition_type,
        sales_uom,
        valid_from,
        valid_to
    FROM {{ ref("stg_sap__a071") }}
    WHERE is_deleted = False
        AND condition_type = 'VKA0'
        AND sales_organization = 'S200'
        AND valid_to >= DATEADD('day', -1, CURRENT_DATE()) -- exclude expired pricing history; a071 otherwise carries every price change since 2012
),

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
        AND condition_type = 'VKA0'

),

a071_uniques AS (
    SELECT DISTINCT 
        client_id, 
        application_id, 
        condition_number,
        condition_type
    FROM a071
),

konp_filtered AS (
    SELECT 
        k.client_id,
        k.condition_type,
        k.application_id,
        k.condition_number,
        k.amount,
        k.currency
    FROM konp k
    INNER JOIN a071_uniques a071
        ON k.client_id = a071.client_id
        AND k.application_id = a071.application_id
        AND k.condition_number = a071.condition_number
        AND k.condition_type = a071.condition_type
),

a071_material_keys AS (
    -- pre-filter mvke_enhanced the same way konp is pre-filtered against a071_uniques below:
    -- categorize_materials is 255M+ rows, but only a handful of materials are actively priced in a071 at a time.
    SELECT DISTINCT material_id
    FROM a071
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
    WHERE material_id IN (SELECT material_id FROM a071_material_keys)

),

{{ enhance_a_table(table_name='a071', is_style=false) }}

combined AS (
    SELECT
        a071.sales_organization,
        a071.distribution_channel,
        a071.store_number,
        a071.material_id,
        a071.pricing_reference_material_id,
        a071.material_type,
        a071.condition_type,
        a071.valid_from,
        a071.valid_to,
        konp.amount,
        konp.currency
    FROM a071_enhanced a071
    INNER JOIN konp_filtered konp -- confirmed doesn't produce any duplicates. The sequence number isn't important in the join...for now.
        ON konp.client_id = a071.client_id
            AND konp.condition_type = a071.condition_type
            AND konp.application_id = a071.application_id
            AND konp.condition_number = a071.condition_number
)

SELECT 
    {{ dbt_utils.generate_surrogate_key(['sales_organization','distribution_channel', 'material_id', 'condition_type']) }} AS channel_pricing_key,
    sales_organization,
    distribution_channel,
    store_number,
    material_id,
    pricing_reference_material_id,
    material_type,
    condition_type,
    valid_from,
    valid_to,
    amount,
    currency,
    'STORE.' || material_type AS price_type
FROM combined