{{
    config(
        materialized='table',
        unique_key='ga_productSku'
    )
}}

WITH int_ga_mw_sap_hierarchy AS (
    SELECT *
    FROM {{ ref('int_ga_mw_sap_hierarchy') }}
)

-- style family information to be included

SELECT * FROM int_ga_mw_sap_hierarchy