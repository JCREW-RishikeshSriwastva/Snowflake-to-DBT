/*
================================================================================
 BVT (Business Validation Test) - Madewell
 File 00: checklist table
--------------------------------------------------------------------------------
 Purpose
   One row per validation check. The dbt macro macros/bvt.sql (on-run-end) reads
   the active rows for every fact model built in the run, runs STAGING_QUERY and
   PROCESSED_QUERY, FULL OUTER JOINs them on KEY and marks the check FAILED when
   ABS(COALESCE(staging, 0) - COALESCE(processed, 0)) > tolerance for TTL_CUST or
   DMD on any key. Results go to EDW_MARKETING.DBT_MARKETING.BVT_OUTPUT.

 Query contract (both queries)
   - return exactly 3 columns: KEY (varchar), TTL_CUST (number), DMD (number)
   - TTL_CUST = a count-type measure, DMD = a sum-type measure (see each check)
   - fully qualified object names, no Jinja, no trailing semicolon
   - must not contain the text $$ (the macro runs them inside $$ blocks)

 Integrity checks
   The staging side returns 0 and the processed side returns the violation
   count multiplied by 10, so a single violation exceeds the default tolerance
   of 5 and fails the check.

 Load order
   00_create_table.sql, then 01_ ... 08_ insert files (one per fact model).
================================================================================
*/

create table if not exists EDW_MARKETING.DBT_MARKETING.BVT_VALIDATION_QUERY (
    check_id            number autoincrement start 1 increment 1,
    table_name          varchar        not null,   -- dbt model name, lower case (matches meta.bvt_table_name)
    brand               varchar        not null,   -- MW / JC
    query_type          varchar        not null,   -- short label, unique per table_name
    check_category      varchar        not null,   -- RECONCILIATION / INTEGRITY / FRESHNESS
    check_description   varchar        not null,   -- what the check validates and which rule it applies
    staging_query       varchar        not null,   -- expected values, recomputed from source / upstream
    processed_query     varchar        not null,   -- actual values, read from the fact
    tolerance           number(38, 2),             -- NULL = project default var('bvt_tolerance') = 5
    is_active           boolean        default true,
    created_at          timestamp_ltz  default current_timestamp(),
    updated_at          timestamp_ltz  default current_timestamp(),
    constraint pk_bvt_validation_query primary key (check_id),
    constraint uq_bvt_validation_query unique (table_name, query_type)
);
