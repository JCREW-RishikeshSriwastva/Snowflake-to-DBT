{% macro create_html_encode_function() %}

CREATE OR REPLACE FUNCTION {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}.html_encode(input_str varchar)
{% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE.html_encode(input_str varchar)
{% else %} {{ target.database }}.{{ target.schema }}.html_encode(input_str varchar)
{% endif %}
    RETURNS STRING
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    HANDLER = 'encode'
AS $$
import html

def encode(input_str):
    if input_str is None:
        return None
    return html.escape(input_str)
$$;

{% endmacro %}