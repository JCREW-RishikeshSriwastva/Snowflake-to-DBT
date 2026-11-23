{{
    config(
        enabled=true,
        materialized='incremental',
        unique_key='package_detail_merge_pk',
        incremental_strategy='merge',
        merge_exclude_columns=['created_at'],
        on_schema_change='sync_all_columns'
    )
}}

/*
  SIT package details fact combining live MAO data with legacy EDW backfill.

  Full refresh: MAO rows UNION ALL legacy rows whose (packages_pk, material_id)
  key is not present in MAO. Incremental: MAO only.

  Grain: one row per package_detail_merge_pk =
    generate_surrogate_key(packages_pk, material_id)
  Quantity is already SUM'd in the intermediate (MAO) and T_ staging (legacy).

  MAO header scope (in the int): fulfillment_id LIKE 'F%'.

  Enabled explicitly while the broader inventory marts folder is disabled.
*/

WITH mao_packages AS (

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
        created_timestamp,
        created_date,
        sap_user_id,
        ext_document_id,
        tracking_number,
        'MAO' AS row_source
    FROM {{ ref('int_inventory__regrain_package_details') }}

),

legacy_packages AS (

    SELECT
        legacy.package_detail_merge_pk,
        legacy.packages_pk,
        legacy.material_id,
        legacy.fulfillment_id,
        legacy.ship_from_location_id,
        legacy.ship_to_location_id,
        legacy.package_id,
        legacy.quantity,
        legacy.created_by,
        legacy.created_timestamp,
        legacy.created_date,
        legacy.sap_user_id,
        legacy.ext_document_id,
        legacy.tracking_number,
        'BW' AS row_source
    FROM {{ ref('stg_edw__t_mao_ful_package_detail') }} AS legacy
    WHERE NOT EXISTS (
        SELECT 1
        FROM mao_packages AS mao
        WHERE mao.packages_pk = legacy.packages_pk
          AND mao.material_id = legacy.material_id
    )

),

combined AS (

    SELECT * FROM mao_packages

    {% if not is_incremental() %}
    UNION ALL
    SELECT * FROM legacy_packages
    {% endif %}

)

SELECT
    *,
    CURRENT_TIMESTAMP() AS created_at,
    CURRENT_TIMESTAMP() AS updated_at
FROM combined
