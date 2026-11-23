{{
    config(
        materialized='table',
        unique_key='STYLE_COLOR_CODE'
    )
}}

WITH
mkt_mw_lily_product_base_last AS (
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
    {% set TABLE_CHECK = adapter.get_relation(
        database=DB,
        schema=SCHEMA,
        identifier='MKT_MW_LILY_PRODUCT_BASE_EN'
    ) %}
 
    {% if TABLE_CHECK is not none %}
        SELECT * FROM {{ TABLE_CHECK }}
    {% else %}
        SELECT
            CAST(NULL AS STRING)    AS BRAND,
            CAST(NULL AS STRING)    AS STYLE_COLOR_CODE,
            CAST(NULL AS STRING)    AS PARENT_ID,
            CAST(NULL AS STRING)    AS TITLE,
            CAST(NULL AS STRING)    AS DESCRIPTION,
            CAST(NULL AS STRING)    AS GENDER,
            CAST(NULL AS STRING)    AS PRODUCT_TYPE,
            CAST(NULL AS STRING)    AS INTERNAL_PRODUCT_TYPE,
            CAST(NULL AS STRING)    AS CLASS_NAME,
            CAST(NULL AS STRING)    AS CAT_NAME,
            CAST(NULL AS STRING)    AS COLOR_ID,
            CAST(NULL AS STRING)    AS COLOR_NAME,
            CAST(NULL AS STRING)    AS ATTRIBUTES,
            CAST(NULL AS STRING)    AS URLS,
            CAST(NULL AS STRING)    AS OCCASION
        WHERE FALSE
    {% endif %}
)

SELECT * FROM mkt_mw_lily_product_base_last