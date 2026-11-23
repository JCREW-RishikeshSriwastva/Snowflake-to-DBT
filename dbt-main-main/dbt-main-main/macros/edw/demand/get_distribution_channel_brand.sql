{% macro get_distribution_channel_brand( distribution_channel_code ) %}

CASE 
    WHEN {{ distribution_channel_code }} in ('I0', 'R3', 'W3','M1') THEN 'JC'
    WHEN {{ distribution_channel_code }} in ('I4', 'F4', 'W4','M4') THEN 'FA'
    WHEN {{ distribution_channel_code }} in ('I6', 'R6','W6','M6','F6') THEN 'MW'
ELSE NULL
END

{% endmacro %}
