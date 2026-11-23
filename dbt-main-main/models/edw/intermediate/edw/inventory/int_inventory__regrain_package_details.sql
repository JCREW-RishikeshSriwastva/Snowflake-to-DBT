{{
    config(
        enabled=true,
    )
}}

/*
  NOTE: Do NOT use this model for MAO fulfillment package details as-sourced.
  Detail lines are SUM'd / regrained to (packages_pk, material_id), so individual
  MAO package_detail rows and per-line package_detail_pk identity are not preserved.
  Use stg_mao__ful_package_detail (and stg_mao__ful_packages) when you need the
  native MAO grain.

  Regrain MAO package detail to (packages_pk, material_id), then join package headers.

  Header scope: fulfillment_id LIKE 'F%'.
  is_deleted = FALSE on header and detail.

  Grain: one row per (packages_pk, material_id).
  Quantity is SUM'd; packages with no detail rows are excluded by INNER JOIN.
*/

WITH packages AS (

    SELECT
        packages_pk,
        fulfillment_id,
        ship_from_location_id,
        ship_to_location_id,
        package_id,
        created_by,
        created_timestamp,
        created_date,
        sap_user_id,
        ext_document_id,
        tracking_number
    FROM {{ ref('stg_mao__ful_packages') }}
    WHERE fulfillment_id LIKE 'F%'
        AND is_deleted = FALSE

),

package_detail_summed AS (

    SELECT
        packages_pk,
        material_id,
        SUM(quantity) AS quantity
    FROM {{ ref('stg_mao__ful_package_detail') }}
    WHERE is_deleted = FALSE
    GROUP BY
        packages_pk,
        material_id

)

SELECT
    {{ dbt_utils.generate_surrogate_key([
        "cast(p.packages_pk as varchar)",
        "cast(pd.material_id as varchar)"
    ]) }} AS package_detail_merge_pk,
    p.packages_pk,
    pd.material_id,
    p.fulfillment_id,
    p.ship_from_location_id,
    p.ship_to_location_id,
    p.package_id,
    pd.quantity,
    p.created_by,
    p.created_timestamp,
    p.created_date,
    p.sap_user_id,
    p.ext_document_id,
    p.tracking_number
FROM packages AS p
INNER JOIN package_detail_summed AS pd
    ON p.packages_pk = pd.packages_pk
