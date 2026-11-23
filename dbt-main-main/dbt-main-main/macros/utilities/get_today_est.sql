{% macro get_today_est(date_part='date') %}
    {% if date_part == 'date' %}
        to_date(convert_timezone('America/New_York',current_timestamp))
    {% elif date_part == 'hour' %}
        date_part(hour,convert_timezone('America/New_York',current_timestamp))
    {% elif date_part == 'minute' %}
        date_part(minute,convert_timezone('America/New_York',current_timestamp))
    {% else %}
        {% do exceptions.warn("Invalid date part passed to get_today_est. Defaulting to date.") %}
        to_date(convert_timezone('America/New_York',current_timestamp))
    {% endif %}
{% endmacro %}





