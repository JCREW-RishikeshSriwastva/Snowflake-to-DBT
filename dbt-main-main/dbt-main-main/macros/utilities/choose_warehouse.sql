{% macro choose_warehouse(incremental_wh, full_load_wh, timeout = 7200) %}
    {% if execute %}
        {% set warehouse = incremental_wh if is_incremental() else full_load_wh %}
        {% do run_query('use warehouse ' ~ warehouse) %}
        {% do run_query('ALTER SESSION SET STATEMENT_TIMEOUT_IN_SECONDS = ' ~ timeout) %}
        {{ log("Using warehouse: " ~ warehouse, info=True) }}
         {{ log("Using timeout limit: " ~ timeout, info=True) }}
    {% endif %}
{% endmacro %}