/*
    Control Report: Paxar Price

    Purpose: Compare legacy EDW.ANALYTICS.T_PAXAR_PRICE with new fact_paxar_price.

    Grain / primary key (legacy ADSO key, aligned to new mart):
      purchase_document_id + document_type + vendor_id + generic_id
      + store_number + document_revision

    Excluded from comparison (intentional / non-parity):
      - document_type_desc: future-state notes T161T enrichment will not match BW
        for some wholesale types (e.g. ZWRJ / ZWRM)
      - location_key / vendor_key: new surrogate keys not present in legacy
      - client_id: not on T_PAXAR_PRICE
      - updated_at: system-generated on both sides

    To get detailed rows that are not aligned, take the Snowflake query generated
    from this model and replace: select * from final
          with: select * from all_records where in_a = false or in_b = false order by 1
*/

{% set old_paxar_price %}

SELECT
    LTRIM(COALESCE(purchase_document_id, ''), '0') AS purchase_document_id,
    COALESCE(document_type, '') AS document_type,
    COALESCE(vendor_id, '') AS vendor_id,
    COALESCE(generic_id, '') AS generic_id,
    COALESCE(store_number, '') AS store_number,
    COALESCE(document_revision, 0) AS document_revision,
    COALESCE(TRIM(vendor_name), '') AS vendor_name,
    push_timestamp,
    ROUND(COALESCE(push_price, 0), 2) AS push_price,
    ROUND(COALESCE(sell_price, 0), 2) AS sell_price
FROM {{ ref('stg_edw__t_paxar_price') }}

{% endset %}


{% set new_fact_paxar_price %}

SELECT
    LTRIM(COALESCE(purchase_document_id, ''), '0') AS purchase_document_id,
    COALESCE(document_type, '') AS document_type,
    COALESCE(vendor_id, '') AS vendor_id,
    COALESCE(generic_id, '') AS generic_id,
    COALESCE(store_number, '') AS store_number,
    COALESCE(document_revision, 0) AS document_revision,
    COALESCE(TRIM(vendor_name), '') AS vendor_name,
    push_timestamp,
    ROUND(COALESCE(push_price, 0), 2) AS push_price,
    ROUND(COALESCE(sell_price, 0), 2) AS sell_price
FROM {{ ref('fact_paxar_price') }}

{% endset %}


{{
    audit_helper.compare_queries(
        a_query     = old_paxar_price,
        b_query     = new_fact_paxar_price,
        primary_key = [
            'purchase_document_id',
            'document_type',
            'vendor_id',
            'generic_id',
            'store_number',
            'document_revision'
        ],
        summarize   = true
    )
}}
