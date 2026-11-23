/*
    Measure #1: day-over-day size change for in-scope tables.

    Grain is one row per (table_id, snapshot_date), unlike the other four marts
    which are one row per table. This is a time series, and it only starts existing
    once fct_table_size_snapshot has been running for a while: the first day
    produces rows with null deltas, the seventh is the first that can produce a
    7-day delta.

    snapshot_days_available makes that explicit, so a null delta is readable as
    "not enough history yet" rather than "no change".
*/

WITH scope AS (
    SELECT * FROM {{ ref('int_mdh__decom_scope') }}
),

snapshots AS (
    SELECT snap.*
    FROM {{ ref('fct_table_size_snapshot') }} AS snap
    INNER JOIN scope
        ON scope.fqn = snap.fqn
),

with_lags AS (
    SELECT
        table_id,
        fqn,
        snapshot_date,
        row_count,
        bytes,
        total_billable_bytes,
        LAG(row_count) OVER (
            PARTITION BY table_id ORDER BY snapshot_date
        ) AS row_count_1d_ago,
        LAG(bytes) OVER (
            PARTITION BY table_id ORDER BY snapshot_date
        ) AS bytes_1d_ago,
        LAG(row_count, 7) OVER (
            PARTITION BY table_id ORDER BY snapshot_date
        ) AS row_count_7d_ago,
        LAG(bytes, 7) OVER (
            PARTITION BY table_id ORDER BY snapshot_date
        ) AS bytes_7d_ago,
        COUNT(*) OVER (PARTITION BY table_id) AS snapshot_days_available,
        snapshot_date = MAX(snapshot_date) OVER (
            PARTITION BY table_id
        ) AS is_latest_snapshot
    FROM snapshots
),

final AS (
    SELECT
        w.table_id,
        w.fqn,
        s.business_area,
        s.is_decom_in_scope,
        w.snapshot_date,
        w.row_count,
        w.bytes,
        w.total_billable_bytes,
        w.row_count - w.row_count_1d_ago AS row_count_delta_1d,
        w.bytes - w.bytes_1d_ago AS bytes_delta_1d,
        w.row_count - w.row_count_7d_ago AS row_count_delta_7d,
        w.bytes - w.bytes_7d_ago AS bytes_delta_7d,
        ROUND(
            DIV0(w.row_count - w.row_count_1d_ago, w.row_count_1d_ago) * 100, 2
        ) AS row_count_pct_change_1d,
        ROUND(
            DIV0(w.bytes - w.bytes_1d_ago, w.bytes_1d_ago) * 100, 2
        ) AS bytes_pct_change_1d,
        ROUND(
            DIV0(w.row_count - w.row_count_7d_ago, w.row_count_7d_ago) * 100, 2
        ) AS row_count_pct_change_7d,
        w.snapshot_days_available,
        w.is_latest_snapshot
    FROM with_lags AS w
    INNER JOIN scope AS s
        ON s.fqn = w.fqn
)

SELECT * FROM final
