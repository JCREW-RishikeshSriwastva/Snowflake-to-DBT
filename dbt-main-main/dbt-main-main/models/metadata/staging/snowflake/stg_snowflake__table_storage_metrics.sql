WITH source AS (
    SELECT * FROM {{ source('snowflake_account_usage', 'table_storage_metrics') }}
),

final AS (
    SELECT
        id AS table_id,
        table_catalog || '.' || table_schema || '.' || table_name AS fqn,
        table_catalog AS snowflake_database,
        table_schema AS snowflake_schema,
        table_name,
        clone_group_id,
        CAST(is_transient AS BOOLEAN) AS is_transient,
        active_bytes,
        time_travel_bytes,
        failsafe_bytes,
        retained_for_clone_bytes,
        active_bytes
            + time_travel_bytes
            + failsafe_bytes
            + retained_for_clone_bytes AS total_billable_bytes,
        table_created,
        table_dropped,
        table_entered_failsafe,
        comment AS table_comment,
        NOT deleted AS is_current
    FROM source
)

SELECT * FROM final
