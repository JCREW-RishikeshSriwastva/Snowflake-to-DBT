{% macro clean_category_function()  %}

CREATE OR REPLACE FUNCTION {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}.get_cat(input_str varchar)
{% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE.get_cat(input_str varchar)
{% else %} {{ target.database }}.{{ target.schema }}.get_cat(input_str varchar)
{% endif %}
    RETURNS STRING
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    HANDLER = 'get_cat'
AS $$

import re

def get_cat(input_str):
    cats = input_str.split('|')
    out = ''
    for cat in cats:
        if cat == 'categories' or 'email' in cat:
            continue
        if out == '':
            out = cat
        else:
            out = out + '~' + cat
    out = out.replace('-', ' ')
    out = out.replace('"', '""')
    return out
$$

{% endmacro %}