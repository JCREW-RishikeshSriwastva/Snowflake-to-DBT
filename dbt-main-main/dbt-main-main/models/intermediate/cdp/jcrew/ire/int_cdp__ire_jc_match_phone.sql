{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
base AS (
    SELECT
        customer_id,
        email,
        COALESCE(NULLIF(primary_phone, ''), NULLIF(secondary_phone, ''), NULLIF(mobile_phone, '')) AS phone
    FROM {{ ref('int_cdp__ire_jc_base') }}
),

phone_eligible AS (
    SELECT customer_id, phone
    FROM base
    WHERE (email IS NULL OR email = '')
      AND phone IS NOT NULL
      AND phone != ''
),

phone_counts AS (
    SELECT phone, COUNT(DISTINCT customer_id) AS profile_count
    FROM phone_eligible
    GROUP BY phone
    HAVING COUNT(DISTINCT customer_id) <= 50
),

eligible AS (
    SELECT pe.customer_id, pe.phone
    FROM phone_eligible pe
    INNER JOIN phone_counts pc
        ON pe.phone = pc.phone
)

SELECT DISTINCT
    LEAST(a.customer_id, b.customer_id) AS customer_id_1,
    GREATEST(a.customer_id, b.customer_id) AS customer_id_2,
    'phone' AS match_rule
FROM eligible a
INNER JOIN eligible b
    ON a.phone = b.phone
    AND a.customer_id < b.customer_id
