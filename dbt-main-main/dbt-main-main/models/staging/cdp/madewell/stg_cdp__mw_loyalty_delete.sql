{{
    config(
        materialized='view',
        unique_key='loyalty_id',
        tags=['cdp', 'cdp_madewell']
    )
}}

SELECT
    TO_VARCHAR(loyalty_id) AS loyalty_id,
    deleted_at,
    reason,
    ingested_datetime,
    file_name
FROM {{ source('src_cdp_raw', 'loyalty_delete_mw') }}
WHERE loyalty_id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY TO_VARCHAR(loyalty_id)
    ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
) = 1
