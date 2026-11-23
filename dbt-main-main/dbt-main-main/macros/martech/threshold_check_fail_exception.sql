{% macro threshold_check_fail_exception(message) %}
    {% if execute and invocation_args_dict.which not in ['docs'] and invocation_args_dict.which in ['run','build'] %}
        {% do exceptions.raise_compiler_error(message) %}
    {% endif %}
{% endmacro %}