/*
Purpose: Stage drop ship inventory allocation and consumption data from MIF.
Source: mif.mif_mif.jc_dropship_control
Grain: One row per jc_dropship_id.
*/

WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('mif_core', 'jc_dropship_control')) }}
    FROM {{ source('mif_core', 'jc_dropship_control') }}
),

renamed AS (
    SELECT
        jc_dropship_id,
        item_id AS material_id,
        dropship_company,
        brand,
        dropship_units AS dropship_units_assigned,
        dropship_dmnd AS dropship_units_consumed,
        IFF(dropship_units - dropship_dmnd > 0, TRUE, FALSE) AS is_dropship_active,
        created_dttm AS created_at,
        created_source,
        last_updated_dttm AS updated_at,
        last_updated_source AS updated_source,
        _fivetran_synced AS last_synced_at
    FROM source
)

SELECT
    jc_dropship_id,
    material_id,
    dropship_company,
    brand,
    dropship_units_assigned,
    dropship_units_consumed,
    is_dropship_active,
    created_at,
    DATE(created_at) AS created_date,
    created_source,
    updated_at,
    DATE(updated_at) AS updated_date,
    updated_source,
    last_synced_at
FROM renamed
