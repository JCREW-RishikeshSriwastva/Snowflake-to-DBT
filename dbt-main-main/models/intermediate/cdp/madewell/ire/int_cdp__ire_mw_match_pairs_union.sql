{{
    config(
        materialized='table',
        tags=['cdp', 'cdp_customer', 'ire'],
        snowflake_warehouse="DBT_L_WH"
    )
}}

SELECT DISTINCT customer_id_1, customer_id_2
FROM (
    SELECT customer_id_1, customer_id_2 FROM {{ ref('int_cdp__ire_mw_match_email') }}
    UNION ALL
    SELECT customer_id_1, customer_id_2 FROM {{ ref('int_cdp__ire_mw_match_address_name') }}
    UNION ALL
    SELECT customer_id_1, customer_id_2 FROM {{ ref('int_cdp__ire_mw_match_uuid') }}
    UNION ALL
    SELECT customer_id_1, customer_id_2 FROM {{ ref('int_cdp__ire_mw_match_bm_cust_nbr') }}
    UNION ALL
    SELECT customer_id_1, customer_id_2 FROM {{ ref('int_cdp__ire_mw_match_phone') }}
)
