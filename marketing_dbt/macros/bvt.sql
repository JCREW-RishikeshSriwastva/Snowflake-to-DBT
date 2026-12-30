{#-
    BVT (Business Validation Test): after every dbt run, reconcile the fact models built in that run against their
    source data and write one result row per check to var('bvt_output_table').

    Flow
      1. bvt_on_run_end(results)   project on-run-end hook. Picks the models of this run that carry meta.bvt_table_name.
                                   Built models are checked; models that failed or were skipped get a NOT BUILT row.
      2. bvt_run_tables(names)     reads the active checks for those table names from var('bvt_checklist_table')
                                   and runs each one. A table with no active checks gets a NO CHECKS row.
      3. each check                runs staging_query and processed_query inside Snowflake (both return key, ttl_cust,
                                   dmd), FULL OUTER JOINs them on key and fails a key when
                                   ABS(COALESCE(staging, 0) - COALESCE(processed, 0)) > tolerance for ttl_cust or dmd.
                                   Status PASSED / FAILED, with the failed key count, biggest differences and a sample
                                   of failed keys. The check runs as dynamic SQL inside a Snowflake Scripting block, so
                                   a broken checklist query (missing object, syntax error, wrong columns) is recorded as
                                   ERROR with the Snowflake message and the remaining checks still run.

    Statuses written: PASSED, FAILED, ERROR, NOT BUILT, NO CHECKS, NO CHECKLIST.
    Manual rerun:     dbt run-operation bvt_run_operation --args '{table_names: [fct_transaction__mw]}'
    Switch off:       --vars '{bvt_enabled: false}'
-#}

{#- Quotes a value as a SQL string literal (NULL when empty). -#}
{% macro bvt_literal(value) -%}
    {%- if value is none or (value | string) == '' -%}null{%- else -%}'{{ value | string | replace("'", "''") }}'{%- endif -%}
{%- endmacro %}


{#- True when a fully qualified table name (database.schema.table) exists. -#}
{% macro bvt_table_exists(fqn) -%}
    {%- set parts = fqn.split('.') -%}
    {%- if parts | length != 3 -%}
        {{ exceptions.raise_compiler_error("BVT: '" ~ fqn ~ "' must be a fully qualified name: database.schema.table") }}
    {%- endif -%}
    {%- set relation = adapter.get_relation(database=parts[0], schema=parts[1], identifier=parts[2]) -%}
    {{ return(relation is not none) }}
{%- endmacro %}


{#- Creates the results table on first use. -#}
{% macro bvt_ensure_output_table() -%}
    {%- do run_query(
        "create table if not exists " ~ var('bvt_output_table') ~ " ("
        ~ "run_id varchar, target_name varchar, table_name varchar, brand varchar, query_type varchar, "
        ~ "check_category varchar, status varchar, failed_keys number, max_cust_diff number(38, 2), "
        ~ "max_dmd_diff number(38, 2), tolerance number(38, 2), failed_key_sample varchar, error_message varchar, "
        ~ "checked_at timestamp_ltz)"
    ) -%}
{%- endmacro %}


{#- Writes one status row that is not the outcome of a check (NOT BUILT, NO CHECKS, NO CHECKLIST). -#}
{% macro bvt_write_status(table_name, brand, status, message) -%}
    {%- do run_query(
        "insert into " ~ var('bvt_output_table')
        ~ " (run_id, target_name, table_name, brand, query_type, check_category, status, error_message, checked_at) select "
        ~ bvt_literal(invocation_id) ~ ", " ~ bvt_literal(target.name) ~ ", " ~ bvt_literal(table_name) ~ ", "
        ~ bvt_literal(brand) ~ ", null, null, " ~ bvt_literal(status) ~ ", "
        ~ bvt_literal((message | string)[:4000] if message else none) ~ ", current_timestamp()"
    ) -%}
{%- endmacro %}


{#- Brand of a model from its brand tags (jc / mw); both or neither -> null. -#}
{% macro bvt_brand_from_tags(tags) -%}
    {%- if 'mw' in tags and 'jc' not in tags -%}MW{%- elif 'jc' in tags and 'mw' not in tags -%}JC{%- endif -%}
{%- endmacro %}


{#- Runs one check and writes its result row. Errors inside the check never reach dbt. -#}
{% macro bvt_run_check(check) -%}
    {%- set output = var('bvt_output_table') -%}
    {%- set common -%}
        {{ bvt_literal(invocation_id) }}, {{ bvt_literal(target.name) }}, {{ bvt_literal(check.table_name) }},
        {{ bvt_literal(check.brand) }}, {{ bvt_literal(check.query_type) }}, {{ bvt_literal(check.check_category) }}
    {%- endset -%}
    {%- set error_insert -%}
        insert into {{ output }}
            (run_id, target_name, table_name, brand, query_type, check_category, status, tolerance, error_message, checked_at)
        select {{ common }}, 'ERROR', {{ check.tolerance }},
    {%- endset -%}

    {%- if '$$' in check.staging_query or '$$' in check.processed_query -%}
        {%- do run_query(error_insert ~ " 'Check query contains $$, which is not supported', current_timestamp()") -%}
    {%- else -%}
        {%- set compare_sql -%}
            insert into {{ output }}
                (run_id, target_name, table_name, brand, query_type, check_category, status, failed_keys,
                 max_cust_diff, max_dmd_diff, tolerance, failed_key_sample, error_message, checked_at)
            with staging as ({{ check.staging_query }}),
            processed as ({{ check.processed_query }}),
            compared as (
                select
                    coalesce(s.key::varchar, p.key::varchar) as key,
                    abs(coalesce(s.ttl_cust, 0) - coalesce(p.ttl_cust, 0)) as cust_diff,
                    abs(coalesce(s.dmd, 0) - coalesce(p.dmd, 0)) as dmd_diff
                from staging as s
                full outer join processed as p
                    on equal_null(s.key::varchar, p.key::varchar)
            ),
            flagged as (
                select *, (cust_diff > {{ check.tolerance }} or dmd_diff > {{ check.tolerance }}) as is_failed
                from compared
            )
            select
                {{ common }},
                iff(count_if(is_failed) > 0, 'FAILED', 'PASSED'),
                count_if(is_failed),
                coalesce(max(cust_diff), 0),
                coalesce(max(dmd_diff), 0),
                {{ check.tolerance }},
                left(listagg(iff(is_failed, coalesce(key, '<NULL>'), null), ', ') within group (order by key), 1000),
                null,
                current_timestamp()
            from flagged
        {%- endset -%}
        {#- The check runs as a string, so even a syntax error is raised at run time and caught by the handler. -#}
        {%- set block -%}
            execute immediate $$
            declare
                check_sql varchar default '{{ compare_sql | replace("\\", "\\\\") | replace("'", "''") }}';
                error_text varchar;
            begin
                execute immediate :check_sql;
            exception
                when other then
                    error_text := left(sqlerrm, 4000);
                    {{ error_insert }} :error_text, current_timestamp();
            end;
            $$
        {%- endset -%}
        {%- do run_query(block) -%}
    {%- endif -%}
{%- endmacro %}


{#- Runs every active check for the given table names (dbt model names, case-insensitive). -#}
{% macro bvt_run_tables(table_names, brands={}) -%}
    {%- if execute and table_names | length > 0 -%}
        {%- do bvt_ensure_output_table() -%}
        {%- set checklist = var('bvt_checklist_table') -%}

        {%- if not bvt_table_exists(checklist) -%}
            {%- for name in table_names -%}
                {%- do bvt_write_status(name, brands.get(name), 'NO CHECKLIST', 'Checklist table ' ~ checklist ~ ' does not exist') -%}
            {%- endfor -%}
        {%- else -%}
            {%- set name_list = [] -%}
            {%- for name in table_names -%}
                {%- do name_list.append(bvt_literal(name | lower)) -%}
            {%- endfor -%}
            {%- set rows = run_query(
                "select lower(table_name), query_type, staging_query, processed_query, "
                ~ "coalesce(tolerance, " ~ var('bvt_tolerance', 5) ~ "), brand, check_category from " ~ checklist
                ~ " where coalesce(is_active, true) and lower(table_name) in (" ~ name_list | join(', ') ~ ")"
                ~ " order by lower(table_name), query_type"
            ).rows -%}

            {%- set checked = [] -%}
            {%- for r in rows -%}
                {%- do checked.append(r[0]) -%}
                {%- do bvt_run_check({
                    'table_name': r[0],
                    'query_type': r[1],
                    'staging_query': r[2] | trim | trim(';') | trim,
                    'processed_query': r[3] | trim | trim(';') | trim,
                    'tolerance': r[4],
                    'brand': r[5] if r[5] else brands.get(r[0]),
                    'check_category': r[6]
                }) -%}
            {%- endfor -%}

            {%- for name in table_names if (name | lower) not in checked -%}
                {%- do bvt_write_status(name | lower, brands.get(name), 'NO CHECKS', 'No active checks in ' ~ checklist) -%}
            {%- endfor -%}
        {%- endif -%}
    {%- endif -%}
{%- endmacro %}


{#- Project on-run-end hook: checks every model of this run that has meta.bvt_table_name. -#}
{% macro bvt_on_run_end(results) -%}
    {%- if execute and var('bvt_enabled', true) -%}
        {%- set built = [] -%}
        {%- set brands = {} -%}
        {%- set not_built = [] -%}
        {%- for res in results -%}
            {%- set bvt_name = res.node.config.meta.get('bvt_table_name') if res.node.resource_type == 'model' else none -%}
            {%- if bvt_name -%}
                {%- do brands.update({bvt_name: bvt_brand_from_tags(res.node.tags) or none}) -%}
                {%- if (res.status | string | upper) == 'SUCCESS' -%}
                    {%- do built.append(bvt_name) -%}
                {%- else -%}
                    {%- do not_built.append((bvt_name, res.status | string | upper, res.message)) -%}
                {%- endif -%}
            {%- endif -%}
        {%- endfor -%}

        {%- if not_built | length > 0 -%}
            {%- do bvt_ensure_output_table() -%}
            {%- for item in not_built -%}
                {%- do bvt_write_status(item[0], brands.get(item[0]), 'NOT BUILT', 'Model status ' ~ item[1] ~ (': ' ~ item[2] if item[2] else '')) -%}
            {%- endfor -%}
        {%- endif -%}
        {%- do bvt_run_tables(built, brands) -%}
    {%- endif -%}
    select 1
{%- endmacro %}


{#- Manual rerun: dbt run-operation bvt_run_operation --args '{table_names: [fct_transaction__mw]}' -#}
{% macro bvt_run_operation(table_names) -%}
    {%- do bvt_run_tables(table_names) -%}
    {{ log('BVT checks written to ' ~ var('bvt_output_table') ~ ' for run ' ~ invocation_id, info=true) }}
{%- endmacro %}
