{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
base AS (
    SELECT * FROM {{ ref('int_cdp__ire_jc_base') }}
    WHERE email IS NOT NULL AND email != ''
),

email_counts AS (
    SELECT LOWER(email) AS email_lower, COUNT(DISTINCT customer_id) AS profile_count
    FROM base
    GROUP BY LOWER(email)
    HAVING COUNT(DISTINCT customer_id) <= 50
),

eligible AS (
    SELECT b.customer_id, LOWER(b.email) AS email_lower
    FROM base b
    INNER JOIN email_counts ec
        ON LOWER(b.email) = ec.email_lower
)

SELECT DISTINCT
    LEAST(a.customer_id, b.customer_id) AS customer_id_1,
    GREATEST(a.customer_id, b.customer_id) AS customer_id_2,
    'email' AS match_rule
FROM eligible a
INNER JOIN eligible b
    ON a.email_lower = b.email_lower
    AND a.customer_id < b.customer_id
