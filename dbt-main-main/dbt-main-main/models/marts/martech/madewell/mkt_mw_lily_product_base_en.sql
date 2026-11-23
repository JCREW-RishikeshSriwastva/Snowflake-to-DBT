{{
    config(
        materialized='table'
    )
}}

WITH
mkt_mw_lily_temp AS (
    SELECT *
    FROM {{ ref('mkt_mw_lily_product_base_en_temp') }}
),

mkt_mw_lily_product_base AS (
    {% if target.name == "qa" %} 
        {% set DB = 'QA_DATASTORE' %}
        {% set SCHEMA = 'MARTS' %}
    {% elif target.name == "prod" %}
        {% set DB = 'PROD_DATASTORE' %}
        {% set SCHEMA = 'MARTS' %}
    {% else %}
        {% set DB = target.database %}
        {% set SCHEMA = target.schema %}        
    {% endif %}

    {% set model_a_name = DB ~ '.' ~ SCHEMA ~ '.mkt_mw_lily_product_base_en' %}
    {% set model_b_name = DB ~ '.' ~ SCHEMA ~ '.mkt_mw_lily_product_base_en_temp' %}

    {% set passed = check_condition('fixed_value', 40000, model_a_name, model_b_name) %}

    {% set model_b_name_delta = DB ~ '.' ~ SCHEMA ~ '.mkt_mw_lily_product_base_en_temp where attributes!=\'{"re-process":"false"}\'' %}

    {% set passed_delta = check_condition('fixed_value_delta', 4000, model_a_name, model_b_name_delta) %}
 
    {% if not passed %}
        {{ log("❌ Threshold condition failed, failing build", info=True) }}
        {{threshold_check_fail_exception("Threshold condition failed, failing build")}}
    {% else %}
        {% if not passed_delta %}
            {{ log("❌ Threshold delta condition failed, failing build", info=True) }}
            {{threshold_check_fail_exception("Threshold delta condition failed, failing build")}}
        {% else %}
            {{ log("✅ Threshold condition passed, loading data", info=True) }}
            SELECT *
            FROM mkt_mw_lily_temp
        {% endif %} 
    {% endif %}  
)

SELECT * FROM mkt_mw_lily_product_base