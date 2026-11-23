{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
base AS (
    SELECT customer_id, UPPER(uuid) AS uuid_upper
    FROM {{ ref('int_cdp__ire_jc_base') }}
    WHERE uuid IS NOT NULL AND uuid != ''
)

SELECT DISTINCT
    LEAST(a.customer_id, b.customer_id) AS customer_id_1,
    GREATEST(a.customer_id, b.customer_id) AS customer_id_2,
    'uuid' AS match_rule
FROM base a
INNER JOIN base b
    ON a.uuid_upper = b.uuid_upper
    AND a.customer_id < b.customer_id
