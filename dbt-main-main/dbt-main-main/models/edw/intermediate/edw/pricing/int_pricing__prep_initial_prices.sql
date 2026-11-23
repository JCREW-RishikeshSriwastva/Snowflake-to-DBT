-- materialized as view (not ephemeral) because snapshot_sap__initial_pricing refs this model directly
{{ config(materialized='view') }}

WITH a905 AS (
    SELECT
        client_id,
        application_id,
        condition_type,
        sales_organization,
        material_id,
        valid_from,
        valid_to,
        condition_number,
        last_synced_at
    FROM {{ ref('stg_sap__a905') }}
    WHERE condition_type = 'ZOPR'
        AND is_deleted   = FALSE
        -- Spot prices (single-day records) excluded per business agreement
        AND valid_from  != valid_to
),

konp AS (
    SELECT
        client_id,
        application_id,
        condition_type,
        condition_number,
        rate      AS amount,
        rate_unit AS currency,
        last_synced_at
    FROM {{ ref('stg_sap__konp') }}
    WHERE is_deleted = FALSE
),

mara AS (
    SELECT
        material_id,
        style_material_id
    FROM {{ ref('stg_sap__mara') }}
    WHERE is_deleted = FALSE
),

joined AS (
    SELECT
        a.sales_organization,
        a.material_id,
        a.valid_from,
        a.valid_to,
        a.condition_number,
        k.amount,
        k.currency,
        -- SAP leaves SATNR blank for style-level materials; COALESCE self-populates for styles
        -- and holds parent style_material_id for SKUs
        COALESCE(m.style_material_id, a.material_id) AS style_material_id,
        -- Snapshot updated_at: reflects the latest SNP Glue sync across either source table
        GREATEST(a.last_synced_at, k.last_synced_at) AS last_synced_at
    FROM a905 AS a
    INNER JOIN konp AS k
        ON  k.client_id        = a.client_id
        AND k.application_id   = a.application_id
        AND k.condition_type   = a.condition_type
        AND k.condition_number = a.condition_number
    LEFT JOIN mara AS m
        ON m.material_id = a.material_id
)

SELECT
    -- Snapshot unique key: tracks each distinct A905+KONP entity across all SAP change patterns
    {{ dbt_utils.generate_surrogate_key([
        'material_id',
        'sales_organization',
        'condition_number',
        'valid_from',
        'valid_to'
    ]) }} AS snapshot_key,
    sales_organization,
    material_id,
    valid_from,
    valid_to,
    condition_number,
    amount,
    currency,
    style_material_id,
    IFF(style_material_id != material_id, TRUE, FALSE) AS is_sku,
    last_synced_at
FROM joined
