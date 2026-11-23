WITH source AS (
    SELECT * FROM {{ source('snowflake_account_usage', 'tables') }}
),

final AS (
    SELECT
        table_id,
        table_catalog || '.' || table_schema || '.' || table_name AS fqn,
        table_catalog AS snowflake_database,
        table_schema AS snowflake_schema,
        table_name,
        table_type,
        CAST(is_transient AS BOOLEAN) AS is_transient,
        row_count,
        bytes,
        retention_time AS time_travel_retention_days,
        created,
        last_altered,
        last_ddl,
        last_ddl_by,
        deleted AS deleted_at,
        comment AS table_comment,
        deleted IS NULL AS is_current
    FROM source
)

SELECT * FROM final
