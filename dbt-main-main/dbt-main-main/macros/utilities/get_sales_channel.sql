{% macro get_sales_channel(distribution_channel_code) %}

{#
  Maps legacy BW distribution channel codes to sales channel values.

  Returns:
    'DIRECT'     for I0, I4, I6, M1, M4, M6
    'RETAIL'     for R3, F4, R6
    'WHOLESALE'  for W3, W6
    NULL         for all other codes

  Example:
    {{ get_sales_channel('distribution_channel') }}
#}

CASE {{ distribution_channel_code }}
    WHEN 'I0' THEN 'DIRECT'
    WHEN 'I4' THEN 'DIRECT'
    WHEN 'I6' THEN 'DIRECT'
    WHEN 'M1' THEN 'DIRECT'
    WHEN 'M4' THEN 'DIRECT'
    WHEN 'M6' THEN 'DIRECT'
    WHEN 'R3' THEN 'RETAIL'
    WHEN 'F4' THEN 'RETAIL'
    WHEN 'R6' THEN 'RETAIL'
    WHEN 'W3' THEN 'WHOLESALE'
    WHEN 'W6' THEN 'WHOLESALE'
    ELSE NULL
END

{% endmacro %}
