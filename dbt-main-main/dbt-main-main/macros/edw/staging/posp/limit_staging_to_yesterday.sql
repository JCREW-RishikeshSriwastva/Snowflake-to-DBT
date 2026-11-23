{% macro limit_posp_staging(date_column_name) %}
    WHERE {{ date_column_name }} >= DATEADD('DAY', -2, current_date() )
{% endmacro %}
