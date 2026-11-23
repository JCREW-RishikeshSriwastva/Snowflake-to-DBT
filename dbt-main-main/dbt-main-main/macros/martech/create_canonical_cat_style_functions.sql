{% macro create_canonical_cat_style_functions() %}

{% do run_query(create_slugify_function()) %}
{% do run_query(create_html_encode_function()) %}
{% do run_query(create_remove_special_chars_function()) %}

{% endmacro %}