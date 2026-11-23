-- depends_on: {{ ref('ref_dates') }}
{{
    config(
        materialized = 'incremental',
        unique_key = 'exchange_rate_key',
        incremental_strategy = 'merge'
    )
}}

/*
    Logic: This model pulls from the historical EDW source and from the new SAP staging model
      On full-refresh:
        1. Take all data from T_Exchange_Rate & stg_sap__tcurr
        2. Union data sets together (scoped to M / USD / CAD,EUR,GBP,HKD)
        3. When same rows exist in both old source v. new, take from new source

      On incremental refresh:
        1. Take changed rows from stg_sap__tcurr using a SAP-only watermark
           (with a short lookback so generated rows cannot starve SAP loads)
        2. Merge into model based on exchange_rate_key column

      Gap-fill (both modes): build a date × currency-pair spine and forward-fill
      each pair independently with the last non-null rate on or before that date
      (LAST_VALUE ... IGNORE NULLS, frame ending at CURRENT ROW). Generated rows
      are stamped source_system = 'dbt_model_exchange_rate' and are never treated
      as original source rates on subsequent incremental runs.
*/

WITH exchange_rate AS (
    SELECT
        pk AS exchange_rate_key,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        last_synced_at
    FROM {{ ref('stg_sap__tcurr') }}
    WHERE exchange_rate_type = 'M'
        AND target_currency = 'USD'
        AND source_currency IN ('CAD', 'EUR', 'GBP', 'HKD')
),

exchange_rate_historical AS (
    SELECT
        pk,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate
    FROM {{ ref('stg_edw__t_exchange_rate') }}
    WHERE exchange_rate_type = 'M'
        AND target_currency = 'USD'
        AND source_currency IN ('CAD', 'EUR', 'GBP', 'HKD')
),

exchange_rate_current AS (
    SELECT
        exchange_rate_key,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        last_synced_at
    FROM exchange_rate
    {% if is_incremental() %}
    -- Watermark on SAP rows only. Gap-filled rows are stamped
    -- source_system = 'dbt_model_exchange_rate'; including all rows would let
    -- prior dbt runs starve later SAP loads whose source timestamp is earlier.
    WHERE last_synced_at >= DATEADD(
        day,
        -2,
        COALESCE(
            (
                SELECT MAX(last_synced_at)
                FROM {{ this }}
                WHERE source_system = 'sap.prd.tcurr_v'
            ),
            '1900-01-01'::timestamp_ntz
        )
    )
    {% endif %}
),

unioned_exchange_rate AS (
    SELECT
        exchange_rate_key,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        last_synced_at,
        'sap.prd.tcurr_v' AS source_system
    FROM exchange_rate_current

    {% if not is_incremental() %}
    UNION ALL
    SELECT
        pk AS exchange_rate_key,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        COALESCE(
            (SELECT MAX(last_synced_at) FROM exchange_rate),
            {{ dbt.current_timestamp() }}::timestamp_ntz
        ) AS last_synced_at,
        'edw.analytics.t_exchange_rate' AS source_system
    FROM exchange_rate_historical
    {% endif %}
),

exchange_rate_final AS (
    SELECT *
    FROM unioned_exchange_rate
    WHERE exchange_rate_date IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY
            exchange_rate_type,
            exchange_rate_date,
            source_currency,
            target_currency
        ORDER BY
            CASE
                WHEN source_system = 'sap.prd.tcurr_v' THEN 1
                WHEN source_system = 'edw.analytics.t_exchange_rate' THEN 2
                ELSE 3
            END,
            last_synced_at DESC
    ) = 1
),

-- Explicit rates only. On incremental, reuse persisted SAP/EDW rows and ignore
-- previously generated gap-fill rows so they cannot seed the forward-fill.
base_rates AS (
    {% if is_incremental() %}
    SELECT
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        last_synced_at,
        source_system
    FROM {{ this }}
    WHERE source_system <> 'dbt_model_exchange_rate'

    UNION ALL
    {% endif %}

    SELECT
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        last_synced_at,
        source_system
    FROM exchange_rate_final
),

base_rates_dedup AS (
    SELECT *
    FROM base_rates
    WHERE exchange_rate_date IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY
            exchange_rate_type,
            exchange_rate_date,
            source_currency,
            target_currency
        ORDER BY
            CASE
                WHEN source_system = 'sap.prd.tcurr_v' THEN 1
                WHEN source_system = 'edw.analytics.t_exchange_rate' THEN 2
                ELSE 3
            END,
            last_synced_at DESC
    ) = 1
),

currency_pairs AS (
    SELECT DISTINCT
        exchange_rate_type,
        source_currency,
        target_currency
    FROM base_rates_dedup
    WHERE exchange_rate_type = 'M'
        AND target_currency = 'USD'
        AND source_currency IN ('CAD', 'EUR', 'GBP', 'HKD')
),

date_currency_spine AS (
    SELECT
        d.date_day AS exchange_rate_date,
        p.exchange_rate_type,
        p.source_currency,
        p.target_currency
    FROM {{ ref('ref_dates') }} d
    CROSS JOIN currency_pairs p
    WHERE d.date_day BETWEEN '2015-01-01'
        AND {{ dbt.current_timestamp() }}::date
),

rates_joined AS (
    SELECT
        s.exchange_rate_type,
        s.exchange_rate_date,
        s.source_currency,
        s.target_currency,
        r.exchange_rate AS explicit_exchange_rate,
        r.last_synced_at AS explicit_last_synced_at,
        r.source_system AS explicit_source_system
    FROM date_currency_spine s
    LEFT JOIN base_rates_dedup r
        ON r.exchange_rate_type = s.exchange_rate_type
        AND r.exchange_rate_date = s.exchange_rate_date
        AND r.source_currency = s.source_currency
        AND r.target_currency = s.target_currency
),

rates_filled AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'exchange_rate_type',
            'exchange_rate_date',
            'source_currency',
            'target_currency'
        ]) }} AS exchange_rate_key,

        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,

        LAST_VALUE(explicit_exchange_rate) IGNORE NULLS OVER (
            PARTITION BY
                exchange_rate_type,
                source_currency,
                target_currency
            ORDER BY exchange_rate_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS exchange_rate,

        -- Carry the source sync time with the rate so gap-fill does not
        -- advance the SAP watermark (see incremental filter above).
        LAST_VALUE(explicit_last_synced_at) IGNORE NULLS OVER (
            PARTITION BY
                exchange_rate_type,
                source_currency,
                target_currency
            ORDER BY exchange_rate_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS last_synced_at,

        COALESCE(
            explicit_source_system,
            'dbt_model_exchange_rate'
        ) AS source_system
    FROM rates_joined
)

SELECT *
FROM rates_filled
WHERE exchange_rate IS NOT NULL
