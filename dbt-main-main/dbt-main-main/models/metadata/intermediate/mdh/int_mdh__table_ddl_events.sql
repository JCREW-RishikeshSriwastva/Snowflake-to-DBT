{{
    config(
        materialized="incremental",
        unique_key=["query_id", "fqn"],
        incremental_strategy="merge",
        on_schema_change="sync_all_columns"
    )
}}

/*
    One row per real DDL event against an in-scope object. SHOW and DESCRIBE are
    dropped here; they are recorded in the same ACCESS_HISTORY column but are reads,
    not changes, and they outnumber genuine DDL by orders of magnitude.

    Comment-only ALTERs are kept rather than filtered, because they are worth being
    able to see, but they are excluded from is_schema_change upstream so they do not
    inflate the DDL change frequency measure.

    Same lookback-window watermark as int_mdh__table_write_events, for the same
    late-arrival reason.
*/

WITH scope AS (
    SELECT fqn FROM {{ ref('int_mdh__decom_scope') }}
),

ddl_events AS (
    SELECT
        ddl.query_id,
        ddl.query_start_time,
        ddl.fqn,
        ddl.object_id,
        ddl.operation_type,
        ddl.ddl_change_type,
        ddl.creation_mode,
        ddl.is_swap,
        ddl.swap_target_fqn,
        ddl.is_schema_change,
        ddl.columns_affected_count,
        ddl.column_sub_operations,
        ddl.has_column_added,
        ddl.has_column_dropped,
        ddl.has_column_type_changed,
        ddl.has_column_comment_changed,
        ddl.user_name
    FROM {{ ref('stg_snowflake__objects_modified_by_ddl') }} AS ddl
    INNER JOIN scope
        ON scope.fqn = ddl.fqn
    WHERE ddl.object_domain = 'Table'
      AND ddl.ddl_change_type <> 'metadata_read'

    {% if is_incremental() %}
        AND ddl.query_start_time >= DATEADD(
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
        role_name,
        warehouse_name,
        start_time,
        total_elapsed_milliseconds
    FROM {{ ref('stg_snowflake__query_history') }}
    WHERE is_successful
),

final AS (
    SELECT
        de.query_id,
        de.fqn,
        de.object_id,
        de.query_start_time,
        de.operation_type,
        de.ddl_change_type,
        de.creation_mode,
        de.is_swap,
        de.swap_target_fqn,
        de.is_schema_change,
        de.columns_affected_count,
        de.column_sub_operations,
        de.has_column_added,
        de.has_column_dropped,
        de.has_column_type_changed,
        de.has_column_comment_changed,
        de.user_name,
        q.query_type,
        q.role_name,
        q.warehouse_name,
        q.total_elapsed_milliseconds
    FROM ddl_events AS de
    INNER JOIN queries AS q
        ON q.query_id = de.query_id
)

SELECT * FROM final
