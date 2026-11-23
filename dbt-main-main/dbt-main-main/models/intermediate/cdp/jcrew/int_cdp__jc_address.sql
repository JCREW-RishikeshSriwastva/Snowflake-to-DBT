{{
    config(
        materialized='table',
        unique_key='address_id',
        tags=['cdp_customer','cdp'],
        snowflake_warehouse="DBT_M_WH"
    )
}}

WITH combined AS (
    SELECT *, 1 AS _tiebreak_prefer_all FROM {{ ref('stg_cdp__jc_address') }}
    UNION ALL
    SELECT *, 0 AS _tiebreak_prefer_all FROM {{ ref('stg_cdp__jc_address_hist') }}
),

by_address AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY address_id
            ORDER BY last_updated_datetime DESC NULLS LAST, _tiebreak_prefer_all DESC
        ) AS _rn
    FROM combined
)

SELECT * EXCLUDE (_tiebreak_prefer_all, _rn)
FROM by_address
WHERE _rn = 1
