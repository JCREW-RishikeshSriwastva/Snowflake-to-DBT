{{
    config(severity='error')
}}

/*
  Asserts that every mart row whose (packages_pk, material_id) exists in live MAO
  is sourced as row_source = 'MAO'. Legacy-only rows are row_source = 'BW'; if such
  a row shares a MAO key, the test fails.

  Returns failing rows; passes when empty.
*/

SELECT
    m.package_detail_merge_pk,
    m.packages_pk,
    m.material_id,
    m.fulfillment_id,
    m.package_id,
    m.row_source
FROM {{ ref('fact_sit_package_details') }} AS m
WHERE EXISTS (
    SELECT 1
    FROM {{ ref('int_inventory__regrain_package_details') }} AS mao
    WHERE mao.packages_pk = m.packages_pk
      AND mao.material_id = m.material_id
)
AND m.row_source != 'MAO'
