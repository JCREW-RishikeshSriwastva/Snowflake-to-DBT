/*
    One row per (query_id, modified object) -- ACCESS_HISTORY.OBJECTS_MODIFIED
    flattened out of its array. This is the "what wrote to this object" spine:
    every DML statement Snowflake has retained (~365 days) appears here.

    The nested `columns` array is deliberately not exposed; it is large enough
    to make a downstream SELECT * expensive, and the column count is the only
    part of it that has proven useful.
*/

WITH source AS (
    SELECT
        ah.query_id,
        ah.query_start_time,
        ah.user_name,
        om.value AS modified_object
    FROM {{ source('snowflake_account_usage', 'access_history') }} AS ah,
        LATERAL FLATTEN(input => ah.objects_modified) AS om
),

final AS (
    SELECT
        query_id,
        query_start_time,
        user_name,
        modified_object:"objectId"::NUMBER AS object_id,
        modified_object:"objectName"::VARCHAR AS fqn,
        modified_object:"objectDomain"::VARCHAR AS object_domain,
        ARRAY_SIZE(modified_object:"columns") AS modified_column_count,
        COUNT(DISTINCT modified_object:"objectName"::VARCHAR)
            OVER (PARTITION BY query_id) AS objects_modified_by_query
    FROM source
)

SELECT * FROM final
