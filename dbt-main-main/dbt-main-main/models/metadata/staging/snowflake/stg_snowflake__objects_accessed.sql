/*
    One row per (query_id, object) read -- the counterpart to
    stg_snowflake__objects_modified, which covers writes.

    ACCESS_HISTORY records reads in two arrays and an object can appear in either
    or both:

      - direct_objects_accessed is what the query names explicitly.
      - base_objects_accessed is what it ultimately reads, resolving views and
        procedures down to the underlying tables.

    Direct is effectively a subset of base for physical tables, so unioning the two
    would just duplicate rows. Instead they are folded into one row per object per
    query carrying both flags, which keeps the distinction that actually matters:
    whether someone wrote SQL against this table by name, or reached it through
    something else. For EDW.ANALYTICS.T_DEMAND over 90 days that split is roughly
    1.6k direct against 5.9k indirect, so collapsing it would hide most of the story.
*/

WITH direct_access AS (
    SELECT
        ah.query_id,
        ah.query_start_time,
        ah.user_name,
        f.value:"objectId"::NUMBER AS object_id,
        f.value:"objectName"::VARCHAR AS fqn,
        f.value:"objectDomain"::VARCHAR AS object_domain,
        TRUE AS is_direct_access,
        FALSE AS is_base_access
    FROM {{ source('snowflake_account_usage', 'access_history') }} AS ah,
        LATERAL FLATTEN(input => ah.direct_objects_accessed) AS f
),

base_access AS (
    SELECT
        ah.query_id,
        ah.query_start_time,
        ah.user_name,
        f.value:"objectId"::NUMBER AS object_id,
        f.value:"objectName"::VARCHAR AS fqn,
        f.value:"objectDomain"::VARCHAR AS object_domain,
        FALSE AS is_direct_access,
        TRUE AS is_base_access
    FROM {{ source('snowflake_account_usage', 'access_history') }} AS ah,
        LATERAL FLATTEN(input => ah.base_objects_accessed) AS f
),

unioned AS (
    SELECT * FROM direct_access
    UNION ALL
    SELECT * FROM base_access
),

final AS (
    SELECT
        query_id,
        query_start_time,
        user_name,
        fqn,
        object_domain,
        MAX(object_id) AS object_id,
        BOOLOR_AGG(is_direct_access) AS is_direct_access,
        BOOLOR_AGG(is_base_access) AS is_base_access
    FROM unioned
    GROUP BY
        query_id,
        query_start_time,
        user_name,
        fqn,
        object_domain
)

SELECT * FROM final
