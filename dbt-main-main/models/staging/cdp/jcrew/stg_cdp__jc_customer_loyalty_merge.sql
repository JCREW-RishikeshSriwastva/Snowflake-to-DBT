{{
    config(
        materialized='view',
        unique_key='customer_id',
        tags=['cdp_customer', 'cdp']
    )
}}

SELECT
    victim_external_customer_id AS customer_id,
    victim_external_customer_id AS external_customer_id
FROM {{ source('src_cdp_raw', 'loyalty_merge_jc') }}
WHERE victim_external_customer_id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY victim_external_customer_id
    ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
) = 1
