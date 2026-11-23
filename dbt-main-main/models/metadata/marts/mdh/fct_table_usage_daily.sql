{{
    config(
        materialized="incremental",
        unique_key=["fqn", "user_name", "access_date"],
        incremental_strategy="merge",
        full_refresh=False,
        tags=["metadata_daily"]
    )
}}

/*
    Who read an in-scope table, and how much, at one row per (table, user, day).

    Day grain is the smallest unit worth keeping forever. ACCESS_HISTORY holds
    roughly 365 days, so this model is configured full_refresh=False: once a day
    ages out of Snowflake's window it exists only here, and a --full-refresh would
    drop the accumulated series. Within the retention window it is fully
    reproducible, so the guard is about protecting the tail, not the recent data.

    Everything is kept rather than filtered, with the noise marked instead:

      - write_query_count covers statements that wrote the table. A MERGE reads its
        own target, so the pipeline maintaining a table registers as one of its
        heaviest consumers. Sum read_query_count for consumption; the two always
        add up to query_count.
      - usage_source_category separates people, BI tools, pipelines and Snowflake
        internals. Do not read it as "real users versus noise": bi_tool traffic is
        people looking at dashboards through a shared login, and for most tables
        here it is the largest genuine consumption signal there is.

    Counts are distinct query_id, so a query touching a table through both a view
    and a direct reference counts once in query_count while still contributing to
    both direct_query_count and indirect_query_count. Those two can therefore sum
    to more than query_count; that overlap is real and not a defect.
*/

WITH scope AS (
    SELECT 
        {{ dbt_utils.star(from=ref('int_mdh__decom_scope')) }}
    FROM {{ ref('int_mdh__decom_scope') }}
),

users AS (
    SELECT
        user_name,
        user_type,
        login_name,
        email,
        is_deleted,
        user_account_last_accessed_on
    FROM {{ ref('snowflake_users') }}
),

access_events AS (
    SELECT
        oa.query_id,
        oa.query_start_time,
        oa.user_name,
        oa.fqn,
        oa.is_direct_access
    FROM {{ ref('stg_snowflake__objects_accessed') }} AS oa
    INNER JOIN scope
        ON scope.fqn = oa.fqn
    WHERE oa.object_domain = 'Table'

    {% if is_incremental() %}
        AND oa.query_start_time >= DATEADD(
            'day',
            -{{ var('metadata_incremental_lookback_days') }},
            (SELECT MAX(access_date) FROM {{ this }})
        )
    {% endif %}
),

-- Reuses the write-event history rather than re-reading OBJECTS_MODIFIED, so a
-- query counts as a write of this table only if it wrote this table specifically.
-- Held to the same window as access_events; a write outside it has no access row
-- left to match, so scanning the full history would only cost time.
writes AS (
    SELECT DISTINCT
        query_id,
        fqn
    FROM {{ ref('int_mdh__table_write_events') }}

    {% if is_incremental() %}
        WHERE query_start_time >= DATEADD(
            'day',
            -{{ var('metadata_incremental_lookback_days') }},
            (SELECT MAX(access_date) FROM {{ this }})
        )
    {% endif %}
),

classified AS (
    SELECT
        ae.query_id,
        ae.query_start_time,
        ae.user_name,
        ae.fqn,
        ae.is_direct_access,
        w.query_id IS NOT NULL AS is_write_query
    FROM access_events AS ae
    LEFT JOIN writes AS w
        ON w.query_id = ae.query_id
        AND w.fqn = ae.fqn
),

daily AS (
    SELECT
        DATE(query_start_time) AS access_date,
        fqn,
        user_name,
        COUNT(DISTINCT query_id) AS query_count,
        COUNT(DISTINCT IFF(is_direct_access, query_id, NULL)) AS direct_query_count,
        COUNT(DISTINCT IFF(is_direct_access, NULL, query_id)) AS indirect_query_count,
        COUNT(DISTINCT IFF(is_write_query, query_id, NULL)) AS write_query_count,
        COUNT(DISTINCT IFF(is_write_query, NULL, query_id)) AS read_query_count,
        MIN(query_start_time) AS first_access_at,
        MAX(query_start_time) AS last_access_at
    FROM classified
    GROUP BY
        DATE(query_start_time),
        fqn,
        user_name
),

final AS (
    SELECT
        d.access_date,
        d.fqn,
        d.user_name,
        s.business_area,
        s.is_decom_in_scope,
        s.is_decom_only,
        COALESCE(u.is_deleted, FALSE) AS is_deleted_user,
        u.user_account_last_accessed_on,
        CASE
            WHEN d.user_name IN (
                '{{ var('metadata_bi_tool_accounts') | join("', '") }}'
            ) THEN 'bi_tool'
            WHEN d.user_name IN (
                '{{ var('metadata_pipeline_accounts') | join("', '") }}'
            ) THEN 'pipeline'
            WHEN d.user_name IN (
                '{{ var('metadata_system_accounts') | join("', '") }}'
            ) THEN 'system'
            -- STARTSWITH rather than LIKE: Snowflake applies no default escape
            -- character, so the underscore in a LIKE pattern silently stays a
            -- wildcard unless an ESCAPE clause is spelled out.
            WHEN COALESCE(u.user_type, '') IN ('SERVICE', 'LEGACY_SERVICE')
                OR STARTSWITH(UPPER(d.user_name), 'SERVICE_')
                THEN 'unclassified_service'
            ELSE 'person'
        END AS usage_source_category,
        d.query_count,
        d.direct_query_count,
        d.indirect_query_count,
        d.write_query_count,
        d.read_query_count,
    FROM daily AS d
    INNER JOIN scope AS s
        ON s.fqn = d.fqn
    LEFT JOIN users AS u
        ON u.user_name = d.user_name
)

SELECT * FROM final
