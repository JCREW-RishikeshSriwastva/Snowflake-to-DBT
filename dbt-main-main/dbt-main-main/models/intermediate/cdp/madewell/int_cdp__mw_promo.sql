{{
    config(
        materialized='table',
        unique_key='promotion_id'
    )
}}
WITH
promotion_raw AS (
    SELECT * FROM {{ ref('stg_cdp__mw_promo_promofeed') }}
),

sfmc_sendjobs AS (
    SELECT * FROM {{ ref('stg_cdp__mw_promo_sendjobs') }}
),

consolidated_all AS (
    SELECT * FROM promotion_raw
    UNION ALL
    SELECT * FROM sfmc_sendjobs
)

SELECT * FROM consolidated_all
