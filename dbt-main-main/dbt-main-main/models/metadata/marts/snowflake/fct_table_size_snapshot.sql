{{
    config(
        materialized="incremental",
        unique_key=["table_id", "snapshot_date"],
        incremental_strategy="merge",
        full_refresh=False,
        tags=["metadata_daily"]
    )
}}

/*
    Daily size snapshot, one row per (table_id, snapshot_date).

    Snowflake exposes only the *current* row_count and bytes for a table; there is
    no historical size series anywhere in ACCOUNT_USAGE. Every day this model does
    not run is a day of size history that can never be recovered, which is why it
    is configured full_refresh=False -- a --full-refresh would drop the table and
    take the entire accumulated series with it.

    Merging on (table_id, snapshot_date) means a same-day rerun overwrites rather
    than duplicates, so running it more than once is harmless.

    Scope is controlled by the metadata_snapshot_databases var rather than the
    decommission seed, since a size series for all of EDW is worth having
    regardless of what is in scope for retirement this quarter.
*/

WITH tables AS (
    SELECT * FROM {{ ref('stg_snowflake__tables') }}
    WHERE is_current
      AND table_type = 'BASE TABLE'
      AND snowflake_database IN ('{{ var('metadata_snapshot_databases') | join("', '") }}')
),

storage AS (
    SELECT * FROM {{ ref('stg_snowflake__table_storage_metrics') }}
    WHERE is_current
),

final AS (
    SELECT
        CURRENT_DATE() AS snapshot_date,
        t.table_id,
        t.fqn,
        t.snowflake_database,
        t.snowflake_schema,
        t.table_name,
        t.table_type,
        t.is_transient,
        t.row_count,
        t.bytes,
        s.active_bytes,
        s.time_travel_bytes,
        s.failsafe_bytes,
        s.retained_for_clone_bytes,
        s.total_billable_bytes,
        t.created,
        t.last_altered,
        t.last_ddl,
        t.last_ddl_by,
        CURRENT_TIMESTAMP() AS snapshot_at
    FROM tables AS t
    LEFT JOIN storage AS s
        ON s.table_id = t.table_id
)

SELECT * FROM final
