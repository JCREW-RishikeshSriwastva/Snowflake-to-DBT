{% macro normalize_base_style_id(col) %}
CASE
    WHEN REGEXP_LIKE(TRIM({{ col }}), '^[0-9]+$')
        THEN TO_VARCHAR(TRY_TO_NUMBER(TRIM({{ col }})))
    ELSE TRIM({{ col }})
END
{% endmacro %}
