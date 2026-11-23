{{
    config(
        materialized="incremental",
        unique_key=["query_id", "fqn"],
        incremental_strategy="merge",
        on_schema_change="sync_all_columns"
    )
}}

/*
    One row per (query_id, object) write against an in-scope object, joined to the
    statement that did the writing. Feeds the load classification, load frequency,
    and merge impact marts.

    Materialized incrementally for two reasons: to stop re-flattening the whole of
    ACCESS_HISTORY on every run, and to keep this history after it ages out of
    Snowflake's ~365 day retention window.

    The watermark reaches back metadata_incremental_lookback_days rather than using
    a strict greater-than on the max timestamp. ACCOUNT_USAGE lands rows up to a few
    hours late but stamped with their original query_start_time, so a strict
    watermark would step over anything that arrived after the previous run and never
    come back for it. Re-scanning a few days and merging on the key is cheap and
    self-healing.
*/

WITH scope AS (
    SELECT fqn FROM {{ ref('int_mdh__decom_scope') }}
),

write_events AS (
    SELECT
        om.query_id,
        om.query_start_time,
        om.fqn,
        om.object_id,
        om.modified_column_count,
        om.objects_modified_by_query
    FROM {{ ref('stg_snowflake__objects_modified') }} AS om
    INNER JOIN scope
        ON scope.fqn = om.fqn
    WHERE om.object_domain = 'Table'

    {% if is_incremental() %}
        AND om.query_start_time >= DATEADD(
            'day',
            -{{ var('metadata_incremental_lookback_days') }},
            (SELECT MAX(query_start_time) FROM {{ this }})
        )
    {% endif %}
),

queries AS (
    SELECT
        query_id,
        query_type,
        user_name,
        role_name,
        warehouse_name,
        start_time,
        end_time,
        total_elapsed_milliseconds,
        rows_inserted,
        rows_updated,
        rows_deleted,
        rows_produced
    FROM {{ ref('stg_snowflake__query_history') }}
    WHERE is_successful
),

final AS (
    SELECT
        we.query_id,
        we.fqn,
        we.object_id,
        we.query_start_time,
        q.query_type,
        CASE
            WHEN q.query_type IN (
                'MERGE', 'COPY', 'INSERT', 'UPDATE', 'CREATE_TABLE_AS_SELECT'
            ) THEN 'load'
            WHEN q.query_type IN ('TRUNCATE_TABLE', 'DELETE') THEN 'clear'
            WHEN q.query_type IN ('CREATE_TABLE', 'DROP', 'ALTER_TABLE') THEN 'structural'
            ELSE 'other'
        END AS write_event_category,
        q.user_name,
        q.role_name,
        q.warehouse_name,
        q.start_time,
        q.end_time,
        q.total_elapsed_milliseconds,
        q.rows_inserted,
        q.rows_updated,
        q.rows_deleted,
        COALESCE(q.rows_inserted, 0)
            + COALESCE(q.rows_updated, 0)
            + COALESCE(q.rows_deleted, 0) AS rows_impacted,
        we.modified_column_count,
        we.objects_modified_by_query,
        -- Row counts come from QUERY_HISTORY and are per-statement, not per-object.
        -- Anything flagged here cannot be attributed to this table alone.
        we.objects_modified_by_query > 1 AS is_multi_target_statement
    FROM write_events AS we
    INNER JOIN queries AS q
        ON q.query_id = we.query_id
)

SELECT * FROM final
