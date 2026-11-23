WITH 
    source AS (
        SELECT 
            {{ dbt_utils.star(from=source('sap','mvke_v')) }}
        FROM {{ source('sap', 'mvke_v') }}
    )

SELECT
    {{ dbt_utils.generate_surrogate_key(['MANDT', 'VKORG', 'MATNR', 'VTWEG']) }} AS pk,
    MANDT AS client_id,
    VKORG AS sales_organization,
    VTWEG AS distribution_channel,
    MATNR AS material_id,
    NULLIF(PMATN, '') AS pricing_reference_material_id,
    MVGR5 AS cross_channel_indicator,
    VDVZL AS distribution_channel_sold_from,
    VDBZL AS distribution_channel_sold_until,
    VMSTA AS markdown_status,
    CASE
        WHEN markdown_status IN ('IM', 'FM') THEN 'M'
        WHEN markdown_status = 'CP' THEN 'F'
        WHEN markdown_status = 'PP' THEN 'P'
        ELSE NULL
    END AS markdown_status_code,
    GLCHANGETIME AS last_synced_at,
    {{ is_deleted_flag() }}
FROM source