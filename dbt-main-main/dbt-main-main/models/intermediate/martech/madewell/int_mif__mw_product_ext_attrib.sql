{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
stg_mw_product_ext_attrib AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product_ext_attrib') }}
)

SELECT * FROM stg_mw_product_ext_attrib