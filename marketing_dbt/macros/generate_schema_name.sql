{#-
    prod: models land in their configured schema as-is (e.g. stg_cdp_jc).
    other targets: prefix with the developer schema (e.g. dbt_jdoe_stg_cdp_jc)
    so personal builds never overwrite shared objects.
-#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- elif target.name == 'prod' -%}
        {{ custom_schema_name | trim }}
    {%- else -%}
        {{ target.schema }}_{{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
