{{
    config(
        materialized='table',
        unique_key='source_customer_id',
        tags=['cdp_customer','cdp'],
        snowflake_warehouse="DBT_M_WH"
    )
}}

WITH combined AS (
    SELECT
        s.*,
        1 AS _tiebreak_prefer_all
    FROM {{ ref('stg_cdp__jc_customer_all') }} AS s

    UNION ALL

    SELECT
        s.*,
        0 AS _tiebreak_prefer_all
    FROM {{ ref('stg_cdp__jc_customer_hist') }} AS s
),

by_customer AS (
    SELECT
        c.*,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY last_updated_datetime DESC NULLS LAST, _tiebreak_prefer_all DESC
        ) AS _rn,
        MIN(rowcreated) OVER (PARTITION BY customer_id) AS _rowcreated_min
    FROM combined AS c
)

SELECT
    * EXCLUDE (_tiebreak_prefer_all, _rn, rowcreated, _rowcreated_min),
    _rowcreated_min AS rowcreated
FROM by_customer
WHERE _rn = 1
