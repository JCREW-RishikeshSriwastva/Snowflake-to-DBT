SELECT
    purchasing_group,
    purchasing_group_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM {{ ref('stg_sap__t024') }}
WHERE is_deleted = FALSE
