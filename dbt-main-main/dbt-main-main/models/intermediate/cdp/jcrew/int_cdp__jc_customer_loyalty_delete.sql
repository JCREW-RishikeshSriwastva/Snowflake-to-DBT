{{
    config(
        materialized='table',
        unique_key='loyalty_customer_id',
        tags=['cdp_customer', 'cdp']
    )
}}

WITH loyalty_dedup AS (
    SELECT
        loyalty_customer_id,
        external_customer_id,
        record_created
    FROM {{ ref('stg_cdp__jc_loyalty_customers') }}
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY loyalty_customer_id
        ORDER BY record_created DESC NULLS LAST
    ) = 1
),

delete_mapped AS (
    SELECT
        l.loyalty_customer_id,
        l.external_customer_id
    FROM loyalty_dedup AS l
    INNER JOIN {{ ref('stg_cdp__jc_loyalty_delete') }} AS d
        ON l.loyalty_customer_id = d.loyalty_id
    WHERE l.external_customer_id IS NOT NULL
)

SELECT
    loyalty_customer_id,
    external_customer_id
FROM delete_mapped
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY external_customer_id
    ORDER BY loyalty_customer_id
) = 1
