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
    WHERE address_type = 'BILLING'
      AND store_flag != 'Y'
      AND zip_code IS NOT NULL AND zip_code != ''
      AND street_address_1 IS NOT NULL AND street_address_1 != ''
      AND first_name IS NOT NULL AND first_name != ''
      AND last_name IS NOT NULL AND last_name != ''
      AND LOWER(first_name) NOT IN ('.', '?', 'x', 'firstname')
      AND LOWER(last_name) NOT IN ('?', 'x', '.', 'missing', 'lastname')
),

address_child_counts AS (
    SELECT
        zip_code,
        UPPER(street_address_1) AS addr1_upper,
        UPPER(street_address_2) AS addr2_upper,
        COUNT(DISTINCT customer_id) AS child_count
    FROM base
    GROUP BY zip_code, UPPER(street_address_1), UPPER(street_address_2)
    HAVING COUNT(DISTINCT customer_id) <= 5000
),

eligible AS (
    SELECT
        b.customer_id,
        b.zip_code,
        UPPER(CONCAT(b.street_address_1, ' ', b.street_address_2)) AS address_combined,
        UPPER(CONCAT(b.first_name, ' ', b.last_name)) AS name_combined,
        LEFT(LOWER(b.last_name), 1) AS last_name_initial
    FROM base b
    INNER JOIN address_child_counts acc
        ON b.zip_code = acc.zip_code
        AND UPPER(b.street_address_1) = acc.addr1_upper
        AND UPPER(b.street_address_2) = acc.addr2_upper
)

SELECT DISTINCT
    LEAST(a.customer_id, b.customer_id) AS customer_id_1,
    GREATEST(a.customer_id, b.customer_id) AS customer_id_2,
    'address_name' AS match_rule
FROM eligible a
INNER JOIN eligible b
    ON a.zip_code = b.zip_code
    AND a.last_name_initial = b.last_name_initial
    AND a.customer_id < b.customer_id
    AND JAROWINKLER_SIMILARITY(a.address_combined, b.address_combined) >= 85
    AND JAROWINKLER_SIMILARITY(a.name_combined, b.name_combined) >= 85
