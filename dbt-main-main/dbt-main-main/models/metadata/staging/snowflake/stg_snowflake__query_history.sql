WITH source AS (
    SELECT * FROM {{ source('snowflake_account_usage', 'query_history') }}
),

final AS (
    SELECT
        query_id,
        query_hash,
        query_type,
        query_tag,
        query_text,
        session_id,
        user_name,
        role_name,
        warehouse_name,
        warehouse_size,
        database_name,
        schema_name,
        execution_status,
        error_code,
        error_message,
        start_time,
        end_time,
        total_elapsed_time AS total_elapsed_milliseconds,
        rows_produced,
        rows_inserted,
        rows_updated,
        rows_deleted,
        rows_unloaded,
        bytes_scanned,
        bytes_written,
        credits_used_cloud_services,
        execution_status = 'SUCCESS' AS is_successful
    FROM source
)

SELECT * FROM final
