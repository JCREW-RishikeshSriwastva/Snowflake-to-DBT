{{
    config(
        materialized='table',
        tags=['cdp_product','cdp']
    )
}}

SELECT * FROM {{ ref('int_cdp__jc_product') }}