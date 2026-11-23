/*
    One row per (query_id, object) DDL event from ACCESS_HISTORY.OBJECT_MODIFIED_BY_DDL.

    Three things to know before using this model:

    1. Most rows are not schema changes. SHOW and DESCRIBE are recorded here too,
       and they dominate by volume. Filter on `is_schema_change` or on
       `ddl_change_type <> 'metadata_read'`.
    2. dbt's persist_docs fires ALTER ... COMMENT on every run, which shows up as
       a real ALTER with sub-operation ALTER_COLUMN_ALTER_COMMENT. Those are
       classified as `comment_only` and excluded from `is_schema_change`, since
       counting them would make every documented model look like it churns daily.
    3. An `ALTER TABLE ... SWAP WITH` writes two rows, one per side of the swap,
       each naming the other in `swap_target_fqn`. Filtering on `fqn` alone is
       therefore sufficient to catch a table participating in a swap.
*/

WITH source AS (
    SELECT
        ah.query_id,
        ah.query_start_time,
        ah.user_name,
        ah.object_modified_by_ddl AS ddl_event
    FROM {{ source('snowflake_account_usage', 'access_history') }} AS ah
    WHERE ah.object_modified_by_ddl IS NOT NULL
),

parsed AS (
    SELECT
        query_id,
        query_start_time,
        user_name,
        ddl_event:"objectId"::NUMBER AS object_id,
        ddl_event:"objectName"::VARCHAR AS fqn,
        ddl_event:"objectDomain"::VARCHAR AS object_domain,
        ddl_event:"operationType"::VARCHAR AS operation_type,
        ddl_event:"properties":"swapTargetName"::VARCHAR AS swap_target_fqn,
        ddl_event:"properties":"creationMode"::VARCHAR AS creation_mode,
        COALESCE(
            TRANSFORM(
                ddl_event:"properties":"columns"::ARRAY,
                col VARIANT -> col:"subOperationType"::VARCHAR
            ),
            ARRAY_CONSTRUCT()
        ) AS column_sub_operations
    FROM source
),

flagged AS (
    SELECT
        *,
        ARRAY_SIZE(column_sub_operations) AS columns_affected_count,
        ARRAY_CONTAINS('ADD'::VARIANT, column_sub_operations) AS has_column_added,
        ARRAY_CONTAINS('DROP'::VARIANT, column_sub_operations) AS has_column_dropped,
        ARRAY_CONTAINS('ALTER_COLUMN_ALTER_TYPE'::VARIANT, column_sub_operations)
            AS has_column_type_changed,
        ARRAY_CONTAINS('ALTER_COLUMN_ALTER_COMMENT'::VARIANT, column_sub_operations)
            AS has_column_comment_changed,
        swap_target_fqn IS NOT NULL AS is_swap
    FROM parsed
),

typed AS (
    SELECT
        *,
        CASE
            WHEN operation_type IN ('SHOW', 'DESCRIBE') THEN 'metadata_read'
            WHEN is_swap THEN 'swap'
            WHEN operation_type = 'DROP' THEN 'drop_object'
            WHEN operation_type = 'CREATE' THEN 'create_object'
            WHEN operation_type = 'REPLACE' THEN 'replace_object'
            WHEN has_column_added OR has_column_dropped OR has_column_type_changed
                THEN 'column_change'
            WHEN has_column_comment_changed THEN 'comment_only'
            ELSE 'other'
        END AS ddl_change_type
    FROM flagged
),

final AS (
    SELECT
        query_id,
        query_start_time,
        user_name,
        object_id,
        fqn,
        object_domain,
        operation_type,
        ddl_change_type,
        creation_mode,
        is_swap,
        swap_target_fqn,
        columns_affected_count,
        column_sub_operations,
        has_column_added,
        has_column_dropped,
        has_column_type_changed,
        has_column_comment_changed,
        ddl_change_type IN (
            'create_object', 'replace_object', 'drop_object', 'column_change'
        ) AS is_schema_change
    FROM typed
)

SELECT * FROM final
