{{
    config(severity='error')
}}

/*
    Asserts that fact_exchange_rate has no multi-day coverage gaps within a
    currency pair. The model gap-fills every calendar date by forward-carrying
    the most recent known rate, so consecutive rates should never be more than
    one day apart. A gap means downstream USD conversions (e.g.
    int_retail_sales_receipts) can join to a missing date and return NULL.

    Returns one row per gap found; passes only when the result set is empty.

    If this test fails:
      1. Check whether fact_exchange_rate was last built via full refresh and
         whether the gap-fill ran (a quick proxy:
         SELECT COUNT(*) FROM fact_exchange_rate
         WHERE source_system = 'dbt_model_exchange_rate').
      2. Re-run the model and confirm the gap dates fall within ref_date's
         2015-01-01..CURRENT_DATE coverage window.
*/

WITH consecutive AS (

    SELECT
        source_currency,
        target_currency,
        exchange_rate_date,
        source_system,
        LEAD(exchange_rate_date) OVER (
            PARTITION BY source_currency, target_currency
            ORDER BY exchange_rate_date
        ) AS next_rate_date,
        DATEDIFF('day', exchange_rate_date, LEAD(exchange_rate_date) OVER (
            PARTITION BY source_currency, target_currency
            ORDER BY exchange_rate_date
        )) AS gap_days

    FROM {{ ref('fact_exchange_rate') }}

)

SELECT
    source_currency,
    target_currency,
    exchange_rate_date  AS gap_starts_after,
    next_rate_date      AS gap_ends_at,
    gap_days            AS missing_days,
    source_system       AS last_row_source

FROM consecutive
WHERE gap_days > 1
  AND next_rate_date IS NOT NULL
  AND exchange_rate_date >= '2015-01-01'
