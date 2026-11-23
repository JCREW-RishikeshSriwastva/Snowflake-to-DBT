/*
    The spine for every BW decommission mart: one row per object on the scoping
    sheet, resolved against Snowflake's own catalog.

    Every mart left joins from this model rather than aggregating up from event
    data, which is what guarantees a static table with zero write activity still
    gets a row instead of silently disappearing.

    The sheet carries objects that are not tables (V_* views), not T_ prefixed,
    and in some cases no longer exist at all. Rather than dropping them, this
    model flags them via object_type and exists_in_snowflake so the gap is visible.
*/

WITH current_tables AS (
    SELECT 
        table_id,
        fqn,
        table_type AS object_type,
        is_transient,
        row_count AS current_row_count,
        bytes AS current_bytes,
        created,
        last_altered,
        last_ddl,
        last_ddl_by,
        table_id IS NOT NULL AS exists_in_snowflake
    FROM {{ ref('current_tables')}}
),

seed AS (
    SELECT 
        UPPER(TRIM(fqn)) AS fqn,
        TRY_TO_BOOLEAN(NULLIF(TRIM(decom_in_scope), '')) AS is_decom_in_scope,
        TRY_TO_BOOLEAN(NULLIF(TRIM(decom_only), '')) AS is_decom_only,
        TRY_TO_BOOLEAN(NULLIF(TRIM(phdata), '')) AS is_phdata_owned,
        NULLIF(TRIM(area), '') AS business_area,
        NULLIF(TRIM(needed), '') AS is_data_still_needed,
        NULLIF(TRIM(complexity), '') AS complexity
    FROM {{ ref('bw_decom_tables') }}
    WHERE NULLIF(TRIM(fqn), '') IS NOT NULL
),

resolved AS (
    SELECT
        c.fqn,
        c.is_decom_in_scope,
        c.is_decom_only,
        c.is_phdata_owned,
        c.business_area,
        c.is_data_still_needed,
        c.complexity,
        t.table_id,
        t.object_type,
        t.is_transient,
        t.current_row_count,
        t.current_bytes,
        t.created,
        t.last_altered,
        t.last_ddl,
        t.last_ddl_by,
        t.exists_in_snowflake
    FROM seed AS c
    LEFT JOIN current_tables AS t
        ON t.fqn = c.fqn
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY c.fqn ORDER BY t.created DESC NULLS LAST
    ) = 1
)

SELECT * FROM resolved
