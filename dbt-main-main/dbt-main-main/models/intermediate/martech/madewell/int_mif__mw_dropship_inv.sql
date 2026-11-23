{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
stg_mw_dropship_inv AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_dropship_inventory') }}
)

SELECT * FROM stg_mw_dropship_inv