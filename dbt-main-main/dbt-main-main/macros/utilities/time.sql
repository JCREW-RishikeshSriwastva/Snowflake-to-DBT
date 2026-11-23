{% macro split_timestamp(col, name = null) %}
    {{ est_timezone(col, name) }},
    {{ utc_timezone(col, name) }}
{% endmacro %}

{% macro est_timezone(col, name) %}
    {% if name %}
        convert_timezone('{{ var("default_timezone") }}', {{ col }}) as {{ name }}_est
    {% else %}
        convert_timezone('{{ var("default_timezone") }}', {{ col }}) as {{ col }}_est
    {% endif %}
{% endmacro %}

{% macro utc_timezone(col, name) %}
    {% if name %}
        {{ col }} as {{ name }}_utc
    {% else %}
        {{ col }} as {{ col }}_utc
    {% endif %}
{% endmacro %}
