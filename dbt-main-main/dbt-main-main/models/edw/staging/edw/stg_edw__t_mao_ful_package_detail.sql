/*
The objective of the T_ Staging DBT models is to load historical data one time and append it to the final DBT marts.
It won't be reused in any other Models.

Once the new DBT marts are signed off by the PBI team and the models have been running successfully for an agreed validation period, the T_ tables will be dropped. Going forward, all historical data and new incremental data will reside only in the DBT marts.

Legacy grain is one row per (packages_pk, material_id):
quantity is SUM'd; other attributes take any filled-in value (MAX ignores NULLs).
Scoped to fulfillment_id LIKE 'F%' to match the MAO header filter.
package_detail_merge_pk hashes packages_pk + material_id.
*/

WITH source AS (
    SELECT *
    FROM {{ source('edw', 't_mao_ful_package_detail') }}

),

renamed AS (
    SELECT
        TO_NUMBER(packages_pk, 38, 0) AS packages_pk,
        fulfillment_id,
        NULLIF(TRIM(ship_from_location_id), '') AS ship_from_location_id,
        NULLIF(TRIM(ship_to_location_id), '') AS ship_to_location_id,
        package_id,
        item_id AS material_id,
        TO_NUMBER(quantity_qty, 38, 0) AS quantity,
        NULLIF(TRIM(created_by), '') AS created_by,
        TO_TIMESTAMP_NTZ(created_timestamp) AS created_timestamp,
        COALESCE(
            TO_DATE(created_date),
            DATE(TO_TIMESTAMP_NTZ(created_timestamp))
        ) AS created_date,
        NULLIF(TRIM(ext_sap_user_id), '') AS sap_user_id,
        NULLIF(TRIM(ext_document_id), '') AS ext_document_id,
        NULLIF(TRIM(tracking_number), '') AS tracking_number
    FROM source
    WHERE fulfillment_id LIKE 'F%'

),

aggregated AS (
    SELECT
        packages_pk,
        material_id,
        MAX(fulfillment_id) AS fulfillment_id,
        MAX(ship_from_location_id) AS ship_from_location_id,
        MAX(ship_to_location_id) AS ship_to_location_id,
        MAX(package_id) AS package_id,
        SUM(quantity) AS quantity,
        MAX(created_by) AS created_by,
        MAX(created_timestamp) AS created_timestamp,
        MAX(created_date) AS created_date,
        MAX(sap_user_id) AS sap_user_id,
        MAX(ext_document_id) AS ext_document_id,
        MAX(tracking_number) AS tracking_number
    FROM renamed
    GROUP BY
        packages_pk,
        material_id
),

final AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            "cast(packages_pk as varchar)",
            "cast(material_id as varchar)"
        ]) }} AS package_detail_merge_pk,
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
        tracking_number
    FROM aggregated

)

SELECT * FROM final
