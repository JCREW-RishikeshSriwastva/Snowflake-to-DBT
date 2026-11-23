{{
    config(
        materialized='view',
        enabled=false
    )
}}

/*
    Diagnostic companion to ctrl_fact_paxar_price.

    Usage in the dbt Cloud IDE:
      Preview as-is → Report 4: high-level summary (Matches / Mismatches / In old not new / Not in old in new)

      Swap the final SELECT to one of the lines below for other reports:

        select * from diag_per_pk
            Report 1 — one row per failing pk; status label + mismatch_detail object

        select * from diag_per_column
            Report 2 — one row per column; count_pk_mismatches and count_is_only_mismatch

        select * from diag_column_detail where column_name = '<col>'
            Report 3 — old_state_value vs. new_state_value for a specific column

    When diagnosing a production failure, enable dbt Cloud defer so that ref() resolves
    to production artifacts if upstream models have not been built in your dev schema.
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
    ctrl_diagnostics(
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
        columns     = [
            'vendor_name',
            'push_timestamp',
            'push_price',
            'sell_price'
        ]
    )
}}
