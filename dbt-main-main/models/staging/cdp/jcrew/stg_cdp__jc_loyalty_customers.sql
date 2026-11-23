{{
    config(
        materialized='view',
        tags=['cdp', 'cdp_jcrew']
    )
}}

SELECT
    TO_VARCHAR(loyalty_customer_id) AS loyalty_customer_id,
    external_customer_id,
    record_created_date AS record_created
FROM {{ source('src_loyalty_jc_prd', 'prd_jc_customers') }}
WHERE loyalty_customer_id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY loyalty_customer_id
    ORDER BY record_created_date DESC NULLS LAST
) = 1
