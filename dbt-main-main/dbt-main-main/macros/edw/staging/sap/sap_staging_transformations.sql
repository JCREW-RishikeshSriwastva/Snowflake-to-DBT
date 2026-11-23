{% macro is_deleted_flag() %}
    gldelflag ='D' AS is_deleted
{% endmacro %}

{% macro general_indicator_flag(column_name, flag='X') %}
    COALESCE( {{ column_name }} = '{{ flag }}', false)
{% endmacro %}