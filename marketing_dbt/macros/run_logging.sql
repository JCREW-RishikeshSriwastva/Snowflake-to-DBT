{#-
    Run logging: one row per model per dbt run in var('run_log_table').
    1. log_model_start()  - model pre_hook: writes status RUNNING with the start time.
    2. log_run_results()  - project on-run-end: for every logged model, sets the final status / seconds / rows / error.
       Models are logged only when their config has meta: {run_log: true}.
       A logged model that never started (skipped because an upstream model failed) gets its own SKIPPED row.
-#}
{% macro log_model_start() -%}
    insert into {{ var('run_log_table') }}
        (run_id, model_name, relation_name, materialization, target_name, warehouse_name, status, start_time)
    select
        '{{ invocation_id }}',
        '{{ this.name }}',
        '{{ this }}',
        '{{ config.get("materialized") }}',
        '{{ target.name }}',
        current_warehouse(),
        'RUNNING',
        sysdate()
{%- endmacro %}


{% macro log_run_results(results) -%}
    {%- if execute and results | length > 0 -%}
        {%- set rows = [] -%}
        {%- for res in results -%}
            {%- if res.node.resource_type == 'model' and res.node.config.meta.get('run_log', false) -%}
                {%- set status = res.status | string | upper -%}
                {%- set secs = res.execution_time if res.execution_time is not none else 0 -%}
                {%- set affected = res.adapter_response.get('rows_affected', none) if res.adapter_response else none -%}
                {%- set message = (res.message | string | replace("'", "''"))[:4000] if status in ['ERROR', 'FAIL'] and res.message else '' -%}
                {%- do rows.append(
                    "select '" ~ invocation_id ~ "' as run_id, '" ~ res.node.name ~ "' as model_name, '"
                    ~ res.node.relation_name ~ "' as relation_name, '" ~ res.node.config.materialized ~ "' as materialization, '"
                    ~ target.name ~ "' as target_name, '" ~ status ~ "' as status, "
                    ~ secs ~ "::number(12,2) as execution_seconds, "
                    ~ (affected if affected is not none else 'null') ~ "::number as rows_affected, '"
                    ~ message ~ "' as error_message"
                ) -%}
            {%- endif -%}
        {%- endfor -%}
        {%- if rows | length > 0 %}
    merge into {{ var('run_log_table') }} as t
    using (
        {{ rows | join('\n        union all\n        ') }}
    ) as s
        on t.run_id = s.run_id and t.model_name = s.model_name
    when matched then update set
        t.status = s.status,
        t.execution_seconds = s.execution_seconds,
        t.end_time = dateadd(millisecond, (s.execution_seconds * 1000)::number, t.start_time),
        t.rows_affected = s.rows_affected,
        t.error_message = nullif(s.error_message, ''),
        t.logged_at = sysdate()
    when not matched then insert
        (run_id, model_name, relation_name, materialization, target_name, status, execution_seconds, rows_affected, error_message)
        values (s.run_id, s.model_name, s.relation_name, s.materialization, s.target_name, s.status, s.execution_seconds, s.rows_affected, nullif(s.error_message, ''))
        {%- else -%}
    select 1
        {%- endif -%}
    {%- else -%}
    select 1
    {%- endif -%}
{%- endmacro %}
