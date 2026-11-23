/*
    Measure #5: how often the table's structure changes, as opposed to its data.

    Two categories of event are deliberately kept out of the schema-change counts
    and reported on their own instead:

      - swaps, because a stage_and_swap table fires an ALTER on every single load.
        Counting those as schema changes would rank the most mechanically stable
        tables in the estate as the most volatile.
      - comment-only ALTERs, which are what dbt's persist_docs emits on each run.

    last_altered is not used anywhere here. It bumps on every data write, so it
    would overcount schema changes by orders of magnitude on any actively loaded
    table.
*/

{% set lookback_days = var('bw_decom_ddl_lookback_days') %}

WITH scope AS (
    SELECT * FROM {{ ref('int_mdh__decom_scope') }}
),

ddl_events AS (
    SELECT * FROM {{ ref('int_mdh__table_ddl_events') }}
    WHERE query_start_time >= DATEADD('day', -{{ lookback_days }}, CURRENT_TIMESTAMP())
),

agg AS (
    SELECT
        fqn,
        COUNT(*) AS ddl_events,
        COUNT_IF(is_schema_change) AS schema_change_events,
        COUNT_IF(ddl_change_type = 'column_change') AS column_change_events,
        COUNT_IF(ddl_change_type = 'create_object') AS create_events,
        COUNT_IF(ddl_change_type = 'replace_object') AS replace_events,
        COUNT_IF(ddl_change_type = 'drop_object') AS drop_events,
        COUNT_IF(ddl_change_type = 'swap') AS swap_events,
        COUNT_IF(ddl_change_type = 'comment_only') AS comment_only_events,
        COUNT_IF(has_column_added) AS column_add_events,
        COUNT_IF(has_column_dropped) AS column_drop_events,
        COUNT_IF(has_column_type_changed) AS column_type_change_events,
        COUNT(DISTINCT IFF(is_schema_change, user_name, NULL))
            AS distinct_schema_changing_users,
        MAX(IFF(is_schema_change, query_start_time, NULL)) AS last_schema_change_at,
        MIN(IFF(is_schema_change, query_start_time, NULL)) AS first_schema_change_at,
        MAX(IFF(is_schema_change, user_name, NULL)) AS last_schema_change_by
    FROM ddl_events
    GROUP BY fqn
),

final AS (
    SELECT
        s.fqn,
        s.business_area,
        s.is_decom_in_scope,
        s.exists_in_snowflake,
        s.created,
        COALESCE(a.ddl_events, 0) AS ddl_events,
        COALESCE(a.schema_change_events, 0) AS schema_change_events,
        COALESCE(a.column_change_events, 0) AS column_change_events,
        COALESCE(a.column_add_events, 0) AS column_add_events,
        COALESCE(a.column_drop_events, 0) AS column_drop_events,
        COALESCE(a.column_type_change_events, 0) AS column_type_change_events,
        COALESCE(a.create_events, 0) AS create_events,
        COALESCE(a.replace_events, 0) AS replace_events,
        COALESCE(a.drop_events, 0) AS drop_events,
        COALESCE(a.swap_events, 0) AS swap_events,
        COALESCE(a.comment_only_events, 0) AS comment_only_events,
        COALESCE(a.distinct_schema_changing_users, 0) AS distinct_schema_changing_users,
        a.first_schema_change_at,
        a.last_schema_change_at,
        a.last_schema_change_by,
        DATEDIFF('day', a.last_schema_change_at, CURRENT_TIMESTAMP())
            AS days_since_last_schema_change,
        ROUND(
            DIV0(COALESCE(a.schema_change_events, 0), {{ lookback_days }}) * 365,
            2
        ) AS schema_changes_per_year,
        -- Snowflake's own last_ddl, kept alongside for cross-checking. A gap
        -- between the two usually means the change predates the retention window.
        s.last_ddl AS snowflake_last_ddl,
        s.last_ddl_by AS snowflake_last_ddl_by,
        {{ lookback_days }} AS lookback_days
    FROM scope AS s
    LEFT JOIN agg AS a
        ON a.fqn = s.fqn
)

SELECT * FROM final
