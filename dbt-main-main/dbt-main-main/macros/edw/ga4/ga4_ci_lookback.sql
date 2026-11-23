{% macro ga4_ci_lookback(column='event_date', days=var('ga4_ci_lookback_days', 15), prefix='AND') %}
    {% if target.name == 'qa' %}
        {{ prefix }} {{ column }} >= DATEADD(day, -{{ days }}, CURRENT_DATE)
    {% endif %}
{% endmacro %}
