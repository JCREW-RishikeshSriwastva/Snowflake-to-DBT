{% macro get_brand(input_col, output_format='brand') %}

{#
  Normalises any brand representation to the requested output format.

  Accepted input values (case-insensitive):
    JCREW brand   : 'J', 'JC', 'JCREW'
    MADEWELL brand: 'M', 'MW', 'MADEWELL'
    FACTORY brand : 'F', 'FA', 'FACTORY'

  output_format options:
    'brand'            (default) -> JCREW, MADEWELL, FACTORY
    'brand_code'                 -> JC, MW, FA
    'brand_code_short'           -> J, M, F

  Examples:
    {{ get_brand('brand_col') }}                       -- JCREW / MADEWELL / FACTORY
    {{ get_brand('brand_col', 'brand_code') }}         -- JC / MW / FA
    {{ get_brand('brand_col', 'brand_code_short') }}   -- J / M / F
#}

{% set conversion_rules %}
    CASE UPPER(TRIM({{ input_col }}))
        WHEN 'J'        THEN 'JCREW'
        WHEN 'JC'       THEN 'JCREW'
        WHEN 'JCREW'    THEN 'JCREW'
        WHEN 'M'        THEN 'MADEWELL'
        WHEN 'MW'       THEN 'MADEWELL'
        WHEN 'MADEWELL' THEN 'MADEWELL'
        WHEN 'F'        THEN 'FACTORY'
        WHEN 'FA'       THEN 'FACTORY'
        WHEN 'FACTORY'  THEN 'FACTORY'
        ELSE NULL
    END
{% endset %}

{% if output_format == 'brand' %}

{{ conversion_rules }}

{% elif output_format == 'brand_code' %}

CASE ({{ conversion_rules }})
    WHEN 'JCREW'    THEN 'JC'
    WHEN 'MADEWELL' THEN 'MW'
    WHEN 'FACTORY'  THEN 'FA'
    ELSE NULL
END

{% elif output_format == 'brand_code_short' %}

CASE ({{ conversion_rules }})
    WHEN 'JCREW'    THEN 'J'
    WHEN 'MADEWELL' THEN 'M'
    WHEN 'FACTORY'  THEN 'F'
    ELSE NULL
END

{% else %}

{{ exceptions.raise_compiler_error(
    "get_brand: invalid value '" ~ output_format ~ "' for parameter output_format. "
    ~ "Accepted values: 'brand', 'brand_code', 'brand_code_short'."
) }}

{% endif %}

{% endmacro %}
