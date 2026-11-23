{{
    config(
        materialized='table',
        unique_key='style_color'
    )
}}

WITH
mkt_mw_lily_product_base AS (
    SELECT DISTINCT style_color_code AS style_color
    FROM {{ ref('mkt_mw_lily_product_base_en') }}
),

mkt_mw_lily_style_color_last AS (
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
        identifier='MKT_MW_LILY_STYLE_COLOR'
    ) %}
 
    {% if TABLE_CHECK is not none %}
        SELECT
            DISTINCT record_create_datetime,
            style_color
        FROM {{ TABLE_CHECK }}
    {% else %}
        SELECT 
            CAST(NULL AS TIMESTAMP_LTZ) AS record_create_datetime,
            CAST(NULL AS STRING) AS style_color
        WHERE FALSE
    {% endif %}
),

mkt_mw_lily_style_color AS (
    SELECT style_color, record_create_datetime
    FROM mkt_mw_lily_style_color_last
    UNION
    SELECT style_color, CURRENT_TIMESTAMP() AS record_create_datetime
    FROM mkt_mw_lily_product_base
    WHERE style_color NOT IN (
        SELECT style_color FROM mkt_mw_lily_style_color_last
    )
)

SELECT style_color, record_create_datetime FROM mkt_mw_lily_style_color ORDER BY style_color