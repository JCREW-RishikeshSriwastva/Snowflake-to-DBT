-- Purpose: Paxar price ticket pushes from SAP /JCREW/PAXAR_LOG
-- Grain: one row per client + purchase document + revision + store + generic
-- Replaces EDW.ANALYTICS.T_PAXAR_PRICE

WITH paxar AS (

    SELECT
        client_id,
        purchase_document_id,
        document_revision,
        document_type,
        vendor_id,
        generic_id,
        store_number,
        push_price,
        sell_price,
        push_timestamp
    FROM {{ ref('stg_sap__paxar_log') }}
    WHERE is_deleted = FALSE

),

document_types AS (

    SELECT
        client_id,
        document_type,
        document_type_desc
    FROM {{ ref('stg_sap__t161t') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

vendors AS (

    SELECT
        client_id,
        vendor_id,
        vendor_key,
        vendor_name
    FROM {{ ref('dim_vendor') }}

),

enriched AS (

    SELECT
        p.purchase_document_id,
        p.document_revision,
        p.client_id,
        p.document_type,
        dt.document_type_desc,
        {{ dbt_utils.generate_surrogate_key(['p.store_number']) }} AS location_key,
        COALESCE(
            v.vendor_key,
            {{ dbt_utils.generate_surrogate_key(['p.client_id', 'p.vendor_id']) }}
        ) AS vendor_key,
        p.store_number,
        p.vendor_id,
        v.vendor_name,
        p.generic_id,
        p.push_timestamp,
        p.push_price,
        p.sell_price
    FROM paxar AS p
    LEFT JOIN document_types AS dt
        ON dt.document_type = p.document_type
        AND dt.client_id = p.client_id
    LEFT JOIN vendors AS v
        ON v.vendor_id = p.vendor_id
        AND v.client_id = p.client_id

)

SELECT
    purchase_document_id,
    document_revision,
    client_id,
    document_type,
    document_type_desc,
    location_key,
    vendor_key,
    store_number,
    vendor_id,
    vendor_name,
    generic_id,
    push_timestamp,
    push_price,
    sell_price,
    CURRENT_TIMESTAMP() AS updated_at
FROM enriched
