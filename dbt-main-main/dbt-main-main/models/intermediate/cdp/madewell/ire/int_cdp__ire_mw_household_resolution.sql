{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
individual_resolution AS (
    SELECT * FROM {{ ref('int_cdp__ire_mw_individual_resolution') }}
),

base AS (
    SELECT * FROM {{ ref('int_cdp__ire_mw_base') }}
),

individual_rowcreated AS (
    SELECT
        ir.individual_id,
        MIN(b.rowcreated) AS min_rowcreated
    FROM individual_resolution ir
    INNER JOIN base b ON ir.customer_id = b.customer_id
    GROUP BY ir.individual_id
),

individual_pii AS (
    SELECT individual_id, last_name, street_address_1, street_address_2, zip_code
    FROM (
        SELECT
            ir.individual_id,
            b.last_name,
            b.street_address_1,
            b.street_address_2,
            b.zip_code,
            ROW_NUMBER() OVER (
                PARTITION BY ir.individual_id
                ORDER BY
                    CASE WHEN b.address_type = 'BILLING' THEN 0 ELSE 1 END,
                    CASE WHEN b.last_name IS NOT NULL AND b.last_name != '' THEN 0 ELSE 1 END,
                    b.last_updated_datetime DESC NULLS LAST
            ) AS rn
        FROM individual_resolution ir
        INNER JOIN base b ON ir.customer_id = b.customer_id
        WHERE b.street_address_1 IS NOT NULL AND b.street_address_1 != ''
          AND b.last_name IS NOT NULL AND b.last_name != ''
          AND b.zip_code IS NOT NULL AND b.zip_code != ''
    )
    WHERE rn = 1
),

household_key AS (
    SELECT
        ip.individual_id,
        FIRST_VALUE(ip.individual_id) OVER (
            PARTITION BY UPPER(ip.last_name), UPPER(ip.street_address_1),
                         UPPER(ip.street_address_2), ip.zip_code
            ORDER BY irc.min_rowcreated ASC NULLS LAST, ip.individual_id ASC
        ) AS master_customer_id
    FROM individual_pii ip
    INNER JOIN individual_rowcreated irc ON ip.individual_id = irc.individual_id
)

SELECT
    ir.customer_id,
    COALESCE(hk.master_customer_id, ir.individual_id) AS master_customer_id
FROM individual_resolution ir
LEFT JOIN household_key hk ON ir.individual_id = hk.individual_id
