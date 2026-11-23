WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('cdp_original_mw', 'c_customerappend'), quote_identifiers=false) }}
    FROM {{ source('cdp_original_mw', 'c_customerappend') }}
),

renamed AS (
    SELECT
        *
    -- remove extra columns if time permits
    FROM source
)

SELECT
    *
FROM renamed