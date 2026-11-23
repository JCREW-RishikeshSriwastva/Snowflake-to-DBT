{{
    config(
        materialized='table',
        unique_key='customer_address_xref_id',
        tags=['cdp_customer','cdp'],
        snowflake_warehouse="DBT_M_WH"
    )
}}

WITH combined AS (
    SELECT
        address_id,
        customer_id,
        last_updated_datetime,
        1 AS _tiebreak_prefer_all
    FROM {{ ref('stg_cdp__mw_customer_address_xref') }}

    UNION ALL

    SELECT
        address_id,
        customer_id,
        last_updated_datetime,
        0 AS _tiebreak_prefer_all
    FROM {{ ref('stg_cdp__mw_customer_address_xref_hist') }}
),

by_pair AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id, address_id
            ORDER BY last_updated_datetime DESC NULLS LAST, _tiebreak_prefer_all DESC
        ) AS _rn
    FROM combined
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['address_id', 'customer_id']) }} AS customer_address_xref_id,
    address_id,
    customer_id,
    last_updated_datetime
FROM by_pair
WHERE _rn = 1
