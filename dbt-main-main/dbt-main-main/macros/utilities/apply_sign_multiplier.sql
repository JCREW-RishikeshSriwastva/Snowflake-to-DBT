{%- macro apply_sign_multiplier(column_prefix, column_name_to_apply, column_name_indicator='debit_credit_indicator', negative_indicator='H') -%}
    {%- if column_prefix -%}
        {{- column_prefix }}.{{ column_name_to_apply }} * IFF({{ column_prefix }}.{{ column_name_indicator }} = '{{ negative_indicator }}', -1, 1)
    {%- else -%}
        {{- column_name_to_apply }} * IFF({{ column_name_indicator }} = '{{ negative_indicator }}', -1, 1)
    {%- endif -%}
{%- endmacro -%}
