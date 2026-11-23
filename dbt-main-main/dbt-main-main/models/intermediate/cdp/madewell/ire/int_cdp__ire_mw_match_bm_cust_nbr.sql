{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
base AS (
    SELECT * FROM {{ ref('int_cdp__ire_mw_base') }}
),

sfc_records AS (
    SELECT customer_id, bm_cust_nbr
    FROM base
    WHERE customer_id LIKE 'SFC_%'
      AND bm_cust_nbr IS NOT NULL
      AND bm_cust_nbr != ''
),

core_records AS (
    SELECT customer_id
    FROM base
    WHERE customer_id NOT LIKE 'SFC_%'
)

SELECT DISTINCT
    LEAST(s.customer_id, c.customer_id) AS customer_id_1,
    GREATEST(s.customer_id, c.customer_id) AS customer_id_2,
    'bm_cust_nbr' AS match_rule
FROM sfc_records s
INNER JOIN core_records c
    ON s.bm_cust_nbr = c.customer_id
