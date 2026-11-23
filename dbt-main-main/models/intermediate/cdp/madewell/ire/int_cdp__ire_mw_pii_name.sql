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
        b.first_name,
        b.middle_name,
        b.last_name,
        b.birth_month,
        b.birth_day,
        ROW_NUMBER() OVER (
            PARTITION BY hr.master_customer_id
            ORDER BY
                CASE WHEN b.first_name != '' AND b.last_name != '' THEN 0 ELSE 1 END,
                CASE WHEN LOWER(b.middle_name) != 'guestuser' THEN 0 ELSE 1 END,
                (
                    IFF(b.first_name != '', 1, 0)
                    + IFF(b.middle_name != '', 1, 0)
                    + IFF(b.last_name != '', 1, 0)
                    + IFF(b.birth_month IS NOT NULL, 1, 0)
                    + IFF(b.birth_day IS NOT NULL, 1, 0)
                ) DESC,
                b.last_updated_datetime DESC NULLS LAST
        ) AS rn
    FROM household_resolution hr
    INNER JOIN base b ON hr.customer_id = b.customer_id
)

SELECT
    master_customer_id,
    first_name,
    middle_name,
    last_name,
    birth_month,
    birth_day
FROM ranked
WHERE rn = 1
