{% macro check_condition(condition_type, fixed_value, model_a, model_b) %}

    {# Extract database, schema, and identifier from fully qualified names #}
    {% set model_a_parts = model_a.split('.') %}

    {% set model_a_db = model_a_parts[0] %}
    {% set model_a_schema = model_a_parts[1] %}
    {% set model_a_identifier = model_a_parts[2] %}

    {# Check if model exist #}
    {% set model_a_relation = adapter.get_relation(database=model_a_db, schema=model_a_schema, identifier=model_a_identifier) %}

    {% if not model_a_relation %}
        {{ return(true) }}
    {% endif %}

    {% if condition_type == 'record_percent' %}
        {% set condition_sql %}
            SELECT 
                (SELECT COUNT(*) FROM {{ model_b }}) >= 0.8 * (SELECT COUNT(*) FROM {{ model_a }}) AS result
        {% endset %}
    {% elif condition_type == 'fixed_value' %}
        {% set condition_sql %}
            SELECT 
                (SELECT COUNT(*) FROM {{ model_b }}) > {{ fixed_value }} AS result
        {% endset %}
    {% elif condition_type == 'fixed_value_delta' %}
        {% set condition_sql %}
            SELECT 
                (SELECT COUNT(*) FROM {{ model_b }}) < {{ fixed_value }} AS result
        {% endset %}
    {% else %}
        {% set condition_sql %}
            SELECT FALSE AS result
        {% endset %}
    {% endif %}
 
    {% set query_result = run_query(condition_sql) %}
    {% if query_result %}
        {% set result_value = query_result.columns[0].values()[0] %}
        {{ return(result_value) }}
    {% else %}
        {{ return(false) }}
    {% endif %}
{% endmacro %}