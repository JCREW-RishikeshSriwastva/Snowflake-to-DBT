{% macro _native_customer_field_column_names() %}
    {{ return([
        'customer_source',
        'customer_id',
        'loyalty_id',
        'uuid',
        'first_name',
        'middle_name',
        'last_name',
        'email',
        'primary_phone',
        'secondary_phone',
        'mobile_phone',
        'birth_month',
        'birth_day',
        'do_not_mail',
        'always_mail',
        'do_not_rent',
        'ds_churn_segment',
        'ds_clv_revenue_one_year',
        'clv_profit_one_year',
        'ds_discount_sensitivity_segment',
        'ds_department_affinity_1',
        'ds_department_affinity_2',
        'ds_department_affinity_3',
        'ds_class_affinity_1',
        'ds_class_affinity_2',
        'ds_class_affinity_3',
        'ds_head_room',
        'ds_persona',
        'ds_flex_1',
        'ds_flex_2',
        'ds_flex_3',
        'ds_flex_4',
        'ds_flex_5',
        'last_updated_datetime',
    ]) }}
{% endmacro %}

{% macro native_customer_field_list() %}
{%- set cols = _native_customer_field_column_names() -%}
{% for c in cols %}
    {{ c }}{{ "," if not loop.last }}
{% endfor %}
{% endmacro %}

{% macro native_customer_field_list_from(rel_alias) %}
{%- set cols = _native_customer_field_column_names() -%}
{% for c in cols %}
    {{ rel_alias }}.{{ c }}{{ "," if not loop.last }}
{% endfor %}
{% endmacro %}

{% macro transaction_customer_field_list() %}
    MD5(UPPER(t.customer_id)) AS customer_id,
    NULL AS loyalty_id,
    NULL AS uuid,
    NULL AS first_name,
    NULL AS middle_name,
    NULL AS last_name,
    t.customer_id AS email,
    NULL AS primary_phone,
    NULL AS secondary_phone,
    NULL AS mobile_phone,
    NULL AS birth_month,
    NULL AS birth_day,
    NULL AS do_not_mail,
    NULL AS always_mail,
    NULL AS do_not_rent,
    NULL AS ds_churn_segment,
    NULL AS ds_clv_revenue_one_year,
    NULL AS clv_profit_one_year,
    NULL AS ds_discount_sensitivity_segment,
    NULL AS ds_department_affinity_1,
    NULL AS ds_department_affinity_2,
    NULL AS ds_department_affinity_3,
    NULL AS ds_class_affinity_1,
    NULL AS ds_class_affinity_2,
    NULL AS ds_class_affinity_3,
    NULL AS ds_head_room,
    NULL AS ds_persona,
    NULL AS ds_flex_1,
    NULL AS ds_flex_2,
    NULL AS ds_flex_3,
    NULL AS ds_flex_4,
    NULL AS ds_flex_5,
    last_updated_datetime,
    'Transaction Header' AS customer_source
{% endmacro %}
