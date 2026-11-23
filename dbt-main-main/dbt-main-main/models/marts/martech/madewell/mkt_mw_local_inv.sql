{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH int_mw_local_inv AS (
    SELECT *
    FROM {{ ref('int_mif__mw_local_inv') }}
    WHERE BRAND='M'
)

SELECT * FROM int_mw_local_inv