{{
    config(
        materialized='table',
        unique_key='customer_id',
        tags=['cdp_customer', 'cdp']
    )
}}

WITH combined AS (
    SELECT external_customer_id
    FROM {{ ref('int_cdp__jc_customer_loyalty_delete') }}
    UNION
    SELECT external_customer_id
    FROM {{ ref('stg_cdp__jc_customer_loyalty_merge') }}
)

SELECT
    'LOY_' || external_customer_id AS customer_id
FROM combined
WHERE external_customer_id IS NOT NULL
