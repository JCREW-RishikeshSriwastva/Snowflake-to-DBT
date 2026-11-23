{{
    config(
        materialized='view',
        enabled=false
    )
}}

/*
    Diagnostic companion to ctrl_fact_sit_package_details.

    Usage in the dbt Cloud IDE:
      Preview as-is → Report 4: high-level summary (Matches / Mismatches / In old not new / Not in old in new)

      Swap the final SELECT to one of the lines below for other reports:

        select * from diag_per_pk
            Report 1 — one row per failing pk; status label + mismatch_detail object
            containing only the columns that differ: { "col": { "A": old, "B": new }, ... }

        select * from diag_per_column
            Report 2 — one row per column; count_pk_mismatches and count_is_only_mismatch
            (how many pks fail on this column alone), ordered by count desc

        select * from diag_column_detail where column_name = '<col>'
            Report 3 — old_state_value vs. new_state_value for a specific column,
            one row per pk that mismatches on that column

    When diagnosing a production failure, enable dbt Cloud defer so that ref() resolves
    to production artifacts if upstream models have not been built in your dev schema.

    Old = legacy EDW (stg_edw__t_mao_ful_package_detail, past year).
    New = live MAO rows in fact_sit_package_details (row_source = 'MAO', past year).
    PK = package_detail_merge_pk (generate_surrogate_key of packages_pk, material_id).
*/

{% set old_fact_sit_package_details %}

    SELECT
        package_detail_merge_pk,
        packages_pk,
        material_id,
        fulfillment_id,
        ship_from_location_id,
        ship_to_location_id,
        package_id,
        quantity,
        created_by,
        created_date,
        sap_user_id,
        ext_document_id,
        tracking_number
    FROM {{ ref('stg_edw__t_mao_ful_package_detail') }}
    WHERE created_date >= DATEADD('year', -1, CURRENT_DATE())

{% endset %}

{% set new_fact_sit_package_details %}

    SELECT
        package_detail_merge_pk,
        packages_pk,
        material_id,
        fulfillment_id,
        ship_from_location_id,
        ship_to_location_id,
        package_id,
        quantity,
        created_by,
        created_date,
        sap_user_id,
        ext_document_id,
        tracking_number
    FROM {{ ref('fact_sit_package_details') }}
    WHERE created_date >= DATEADD('year', -1, CURRENT_DATE())

{% endset %}

{{
    ctrl_diagnostics(
        a_query     = old_fact_sit_package_details,
        b_query     = new_fact_sit_package_details,
        primary_key = 'package_detail_merge_pk',
        columns     = [
            'packages_pk',
            'fulfillment_id',
            'ship_from_location_id',
            'ship_to_location_id',
            'package_id',
            'material_id',
            'quantity',
            'created_by',
            'created_date',
            'sap_user_id',
            'ext_document_id',
            'tracking_number'
        ]
    )
}}
