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
        b.street_address_1,
        b.street_address_2,
        b.city,
        b.state,
        b.zip_code,
        b.zip_code_extension,
        b.country,
        b.country_code,
        b.address_type,
        b.store_flag,
        b.do_not_mail,
        ROW_NUMBER() OVER (
            PARTITION BY hr.master_customer_id
            ORDER BY
                CASE WHEN b.address_type = 'BILLING' THEN 0 ELSE 1 END,
                b.last_updated_datetime DESC NULLS LAST,
                CASE WHEN COALESCE(b.do_not_mail, 'N') != 'Y' THEN 0 ELSE 1 END,
                (
                    IFF(b.street_address_1 != '', 1, 0)
                    + IFF(b.city != '', 1, 0)
                    + IFF(b.state != '', 1, 0)
                    + IFF(b.zip_code != '', 1, 0)
                    + IFF(b.country != '', 1, 0)
                ) DESC
        ) AS rn
    FROM household_resolution hr
    INNER JOIN base b ON hr.customer_id = b.customer_id
    WHERE b.street_address_1 IS NOT NULL AND b.street_address_1 != ''
)

SELECT
    master_customer_id,
    street_address_1,
    street_address_2,
    city,
    state,
    zip_code,
    zip_code_extension,
    country,
    country_code,
    address_type,
    store_flag,
    do_not_mail
FROM ranked
WHERE rn = 1
