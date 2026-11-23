{{
    config(
        materialized="view",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH a905 AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_sap__a905'), quote_identifiers=False) }}
    FROM 
        {{ ref('stg_sap__a905')}}
    WHERE 
        is_deleted = False
        AND sales_organization = 'S200'
),

mara AS (
    SELECT
        material_id,
        style_material_id
    FROM
        {{ ref('stg_sap__mara')}}
    WHERE 
        is_deleted = False
),

konp AS (
    SELECT
        client_id,
        condition_type,
        application_id, 
        condition_number,
        rate AS amount,
        rate_unit AS currency,
        last_synced_at
    FROM 
        {{ ref('stg_sap__konp')}}
    WHERE 
        is_deleted = False
)

SELECT
    {{ dbt_utils.generate_surrogate_key([
        'a905.material_id',
        'a905.condition_type',
        'a905.valid_from']) }} AS pk,
    a905.material_id,
    a905.condition_type,
    a905.valid_from,
    a905.valid_to,
    mara.style_material_id,
    a905.sales_organization,
    konp.amount,
    konp.currency,
    konp.last_synced_at
FROM a905
INNER JOIN konp
    ON konp.client_id = a905.client_id
        AND konp.condition_type = a905.condition_type
        AND konp.application_id = a905.application_id
        AND konp.condition_number = a905.condition_number
INNER JOIN mara
    ON mara.material_id = a905.material_id
