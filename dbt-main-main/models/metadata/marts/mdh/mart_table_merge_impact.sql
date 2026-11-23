/*
    Measure #4: how many rows a merge actually moves, and whether that is growing.

    QUERY_HISTORY reports rows_inserted / rows_updated / rows_deleted per statement,
    not per target object. For a single-target MERGE, which is the overwhelmingly
    common case here, that is the same thing. Where a statement wrote to more than
    one object the numbers cannot be attributed to this table, so those events are
    excluded from every row-count aggregate and counted separately in
    merge_events_multi_target_excluded, rather than being silently summed in.

    Trend is last 30 days against the preceding 30 to 90 days. Both windows sit
    comfortably inside ACCESS_HISTORY retention, so this works from day one rather
    than needing months of accumulated snapshots.
*/

{% set lookback_days = var('bw_decom_write_lookback_days') %}

WITH scope AS (
    SELECT * FROM {{ ref('int_mdh__decom_scope') }}
),

merges AS (
    SELECT * FROM {{ ref('int_mdh__table_write_events') }}
    WHERE query_type = 'MERGE'
      AND query_start_time >= DATEADD('day', -{{ lookback_days }}, CURRENT_TIMESTAMP())
),

attributable AS (
    SELECT
        fqn,
        query_start_time,
        IFF(is_multi_target_statement, NULL, rows_inserted) AS rows_inserted,
        IFF(is_multi_target_statement, NULL, rows_updated) AS rows_updated,
        IFF(is_multi_target_statement, NULL, rows_deleted) AS rows_deleted,
        IFF(is_multi_target_statement, NULL, rows_impacted) AS rows_impacted,
        IFF(is_multi_target_statement, NULL, total_elapsed_milliseconds)
            AS total_elapsed_milliseconds,
        is_multi_target_statement
    FROM merges
),

agg AS (
    SELECT
        fqn,
        COUNT(*) AS merge_events,
        COUNT_IF(is_multi_target_statement) AS merge_events_multi_target_excluded,
        MIN(query_start_time) AS first_merge_at,
        MAX(query_start_time) AS last_merge_at,
        SUM(rows_inserted) AS total_rows_inserted,
        SUM(rows_updated) AS total_rows_updated,
        SUM(rows_deleted) AS total_rows_deleted,
        SUM(rows_impacted) AS total_rows_impacted,
        ROUND(AVG(rows_inserted)) AS avg_rows_inserted_per_merge,
        ROUND(AVG(rows_updated)) AS avg_rows_updated_per_merge,
        ROUND(AVG(rows_deleted)) AS avg_rows_deleted_per_merge,
        ROUND(AVG(rows_impacted)) AS avg_rows_impacted_per_merge,
        ROUND(MEDIAN(rows_impacted)) AS median_rows_impacted_per_merge,
        MAX(rows_impacted) AS max_rows_impacted_per_merge,
        ROUND(AVG(total_elapsed_milliseconds) / 1000.0, 1) AS avg_merge_seconds,
        ROUND(AVG(
            IFF(
                query_start_time >= DATEADD('day', -30, CURRENT_TIMESTAMP()),
                rows_impacted,
                NULL
            )
        )) AS avg_rows_impacted_last_30d,
        ROUND(AVG(
            IFF(
                query_start_time < DATEADD('day', -30, CURRENT_TIMESTAMP())
                    AND query_start_time >= DATEADD('day', -90, CURRENT_TIMESTAMP()),
                rows_impacted,
                NULL
            )
        )) AS avg_rows_impacted_prior_30_to_90d
    FROM attributable
    GROUP BY fqn
),

final AS (
    SELECT
        s.fqn,
        s.business_area,
        s.is_decom_in_scope,
        s.exists_in_snowflake,
        s.current_row_count,
        COALESCE(a.merge_events, 0) AS merge_events,
        COALESCE(a.merge_events_multi_target_excluded, 0)
            AS merge_events_multi_target_excluded,
        a.first_merge_at,
        a.last_merge_at,
        a.total_rows_inserted,
        a.total_rows_updated,
        a.total_rows_deleted,
        a.total_rows_impacted,
        a.avg_rows_inserted_per_merge,
        a.avg_rows_updated_per_merge,
        a.avg_rows_deleted_per_merge,
        a.avg_rows_impacted_per_merge,
        a.median_rows_impacted_per_merge,
        a.max_rows_impacted_per_merge,
        a.avg_merge_seconds,
        a.avg_rows_impacted_last_30d,
        a.avg_rows_impacted_prior_30_to_90d,
        ROUND(
            DIV0(
                a.avg_rows_impacted_last_30d - a.avg_rows_impacted_prior_30_to_90d,
                a.avg_rows_impacted_prior_30_to_90d
            ) * 100,
            1
        ) AS merge_impact_trend_pct,
        -- How much of the table a typical merge touches. Approaching or exceeding
        -- 100% means the merge is effectively a full reload wearing a merge's
        -- clothes, which changes the rebuild conversation entirely.
        ROUND(
            DIV0(a.avg_rows_impacted_per_merge, s.current_row_count) * 100,
            1
        ) AS avg_pct_of_table_touched_per_merge,
        {{ lookback_days }} AS lookback_days
    FROM scope AS s
    LEFT JOIN agg AS a
        ON a.fqn = s.fqn
)

SELECT * FROM final
