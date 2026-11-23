{% macro create_slugify_function()  %}

CREATE OR REPLACE FUNCTION {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}.slugify(input_str varchar)
{% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE.slugify(input_str varchar)
{% else %} {{ target.database }}.{{ target.schema }}.slugify(input_str varchar)
{% endif %}
    RETURNS STRING
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    HANDLER = 'slugify'
AS $$
import unicodedata
import re

def slugify(input_str):
    if input_str is None:
        return None

    nfkd_form = unicodedata.normalize('NFKD', input_str)
    ascii_str = ''.join([c for c in nfkd_form if ord(c) < 128])
    cleaned = re.sub(r"[^\w\s-]", "", ascii_str)
    cleaned = cleaned.strip().lower()
    return re.sub(r"[-\s]+", "-", cleaned)
$$

{% endmacro %}