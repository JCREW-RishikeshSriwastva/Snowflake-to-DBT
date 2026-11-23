/*
  Control report: compare legacy EDW records to live MAO records as landed in
  fact_sit_package_details, both scoped to the past year.

  Old = stg_edw__t_mao_ful_package_detail (already SUM'd to packages_pk +
  material_id, F% filtered).
  New = fact_sit_package_details WHERE row_source = 'MAO'.

  PK = package_detail_merge_pk = generate_surrogate_key(packages_pk, material_id).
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
    audit_helper.compare_queries(
        a_query=old_fact_sit_package_details,
        b_query=new_fact_sit_package_details,
        primary_key='package_detail_merge_pk',
        summarize=true
    )
}}
