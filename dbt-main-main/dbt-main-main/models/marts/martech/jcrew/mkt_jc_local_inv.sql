{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH int_jc_local_inv AS (
    SELECT *
    FROM {{ ref('int_mif__cpr__jc_local_inv') }}
    WHERE BRAND='J'
)

SELECT * FROM int_jc_local_inv