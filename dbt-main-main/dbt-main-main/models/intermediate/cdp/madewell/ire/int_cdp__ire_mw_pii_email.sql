{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
household_resolution AS (
    SELECT * FROM {{ ref('int_cdp__ire_mw_household_resolution') }}
),

base AS (
    SELECT * FROM {{ ref('int_cdp__ire_mw_base') }}
),

ranked AS (
    SELECT
        hr.master_customer_id,
        b.email,
        b.do_not_mail,
        ROW_NUMBER() OVER (
            PARTITION BY hr.master_customer_id
            ORDER BY
                CASE WHEN b.email IS NOT NULL AND b.email != '' THEN 0 ELSE 1 END,
                CASE WHEN b.email NOT LIKE '%@marketplace.amazon%' THEN 0 ELSE 1 END,
                CASE WHEN COALESCE(b.do_not_mail, 'N') != 'Y' THEN 0 ELSE 1 END,
                b.last_updated_datetime DESC NULLS LAST
        ) AS rn
    FROM household_resolution hr
    INNER JOIN base b ON hr.customer_id = b.customer_id
)

SELECT
    master_customer_id,
    email,
    do_not_mail
FROM ranked
WHERE rn = 1
