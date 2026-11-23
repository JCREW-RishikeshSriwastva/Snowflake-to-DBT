WITH source AS (
    SELECT * FROM {{ source('posp','ITM_ITEM') }}
)

SELECT
    item_id AS item_id,
    organization_id AS organization_id,
    merch_level_3 AS merchandise_level_3,
    merch_level_4 AS merchandise_level_4
FROM source
WHERE _fivetran_deleted = False
