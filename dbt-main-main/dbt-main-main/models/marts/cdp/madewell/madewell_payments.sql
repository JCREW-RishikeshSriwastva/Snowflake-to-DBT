{{
    config(
        materialized='table'
    )
}}

SELECT * FROM {{ ref('stg_cdp__payment_method') }}