{% macro generate_database_name(custom_database_name=none, node=none) -%}

    {%- set default_database = target.database -%}

    {%- if custom_database_name is none -%}

        {{ default_database }}

    {%- else -%}

            {%- if target.name == 'dev' -%}

                {{ default_database | trim }}

            {%- else -%}

                {{ target.name + "_" + custom_database_name | trim }}

            {%- endif -%}

    {%- endif -%}

{%- endmacro %}
