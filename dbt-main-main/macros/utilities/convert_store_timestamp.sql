{% macro convert_from_ntz_by_timezone(timestamp_col, target_timezone='America/New_York') %}
        CONVERT_TIMEZONE(COALESCE(snowflake_timezone, 'America/New_York'), '{{ target_timezone }}', {{ timestamp_col }})
{% endmacro %}
