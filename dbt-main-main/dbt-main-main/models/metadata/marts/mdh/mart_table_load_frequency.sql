/*
    Measure #3: how often each in-scope table is loaded.

    Two things had to be right for the cadence bucket to mean anything.

    First, cadence is bucketed on the gap between loads, not on the share of days
    in the window that saw a load. T_MAP_PLANNED_RPT_INTRADAY loads every 30 minutes
    and a plain nightly table loads once a day, but both touch 100% of days, so a
    share-of-days rule cannot separate them.

    Second, consecutive statements are collapsed into load runs before the gaps are
    measured. Several pipelines here fire a burst of statements within the same
    second: T_CALENDAR issues about six and T_EXCHANGE_RATE about ten, once a day.
    Measuring raw statement gaps puts the median at zero seconds and calls both of
    them hourly, when they are plainly daily. Grouping anything inside
    bw_decom_load_run_gap_minutes into a single run fixes that without disturbing
    genuinely frequent tables, whose gaps are tens of minutes apart.

    Only load events count. The DELETE half of a delete-then-merge pipeline is part
    of one load, not a second one.
*/

{% set lookback_days = var('bw_decom_frequency_lookback_days') %}
{% set run_gap_minutes = var('bw_decom_load_run_gap_minutes') %}

WITH scope AS (
    SELECT * FROM {{ ref('int_mdh__decom_scope') }}
),

load_events AS (
    SELECT
        fqn,
        query_start_time
    FROM {{ ref('int_mdh__table_write_events') }}
    WHERE write_event_category = 'load'
      AND query_start_time >= DATEADD('day', -{{ lookback_days }}, CURRENT_TIMESTAMP())
),

statement_gaps AS (
    SELECT
        fqn,
        query_start_time,
        DATEDIFF(
            'second',
            LAG(query_start_time) OVER (PARTITION BY fqn ORDER BY query_start_time),
            query_start_time
        ) AS seconds_since_previous_statement
    FROM load_events
),

runs AS (
    SELECT
        fqn,
        query_start_time,
        SUM(
            IFF(
                seconds_since_previous_statement IS NULL
                    OR seconds_since_previous_statement > {{ run_gap_minutes }} * 60,
                1,
                0
            )
        ) OVER (
            PARTITION BY fqn ORDER BY query_start_time ROWS UNBOUNDED PRECEDING
        ) AS load_run_id
    FROM statement_gaps
),

run_boundaries AS (
    SELECT
        fqn,
        load_run_id,
        MIN(query_start_time) AS run_started_at,
        COUNT(*) AS statements_in_run
    FROM runs
    GROUP BY fqn, load_run_id
),

run_gaps AS (
    SELECT
        fqn,
        run_started_at,
        statements_in_run,
        DATEDIFF(
            'second',
            LAG(run_started_at) OVER (PARTITION BY fqn ORDER BY run_started_at),
            run_started_at
        ) / 3600.0 AS hours_since_previous_run
    FROM run_boundaries
),

agg AS (
    SELECT
        fqn,
        COUNT(*) AS load_runs,
        SUM(statements_in_run) AS load_statements,
        AVG(statements_in_run) AS avg_statements_per_run,
        COUNT(DISTINCT DATE(run_started_at)) AS distinct_load_days,
        MIN(run_started_at) AS first_load_at,
        MAX(run_started_at) AS last_load_at,
        MEDIAN(hours_since_previous_run) AS median_hours_between_loads,
        MIN(hours_since_previous_run) AS min_hours_between_loads,
        MAX(hours_since_previous_run) AS max_hours_between_loads
    FROM run_gaps
    GROUP BY fqn
),

final AS (
    SELECT
        s.fqn,
        s.business_area,
        s.is_decom_in_scope,
        s.exists_in_snowflake,
        COALESCE(a.load_runs, 0) AS load_runs,
        COALESCE(a.load_statements, 0) AS load_statements,
        ROUND(a.avg_statements_per_run, 2) AS avg_statements_per_run,
        COALESCE(a.distinct_load_days, 0) AS distinct_load_days,
        a.first_load_at,
        a.last_load_at,
        DATEDIFF('day', a.last_load_at, CURRENT_TIMESTAMP()) AS days_since_last_load,
        ROUND(DIV0(a.load_runs, a.distinct_load_days), 2) AS avg_loads_per_active_day,
        ROUND(DIV0(a.distinct_load_days, {{ lookback_days }}), 4) AS share_of_days_with_a_load,
        ROUND(a.median_hours_between_loads, 2) AS median_hours_between_loads,
        ROUND(a.min_hours_between_loads, 2) AS min_hours_between_loads,
        ROUND(a.max_hours_between_loads, 2) AS max_hours_between_loads,
        CASE
            WHEN COALESCE(a.load_runs, 0) = 0 THEN 'no_activity_in_window'
            WHEN a.load_runs = 1 THEN 'single_load_in_window'
            WHEN a.median_hours_between_loads <= 2 THEN 'hourly_or_more'
            WHEN a.median_hours_between_loads <= 36 THEN 'daily'
            WHEN a.median_hours_between_loads <= 240 THEN 'weekly'
            WHEN a.median_hours_between_loads <= 1080 THEN 'monthly'
            ELSE 'infrequent_or_ad_hoc'
        END AS load_cadence_bucket,
        {{ lookback_days }} AS lookback_days,
        {{ run_gap_minutes }} AS load_run_gap_minutes
    FROM scope AS s
    LEFT JOIN agg AS a
        ON a.fqn = s.fqn
)

SELECT * FROM final
