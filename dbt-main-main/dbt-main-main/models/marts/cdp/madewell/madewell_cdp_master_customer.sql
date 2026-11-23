{{
    config(
        materialized='table',
        tags=['cdp', 'master_customer'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

WITH
ire_resolution AS (
    SELECT
        customer_id,
        master_customer_id
    FROM {{ ref('int_cdp__ire_mw_household_resolution') }}
)

SELECT
    customer_id,
    master_customer_id,
    CURRENT_TIMESTAMP() AS updated_at
FROM ire_resolution
