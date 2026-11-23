{{
    config(
        materialized='table',
        pre_hook='{{ create_refine_id_function() }}',
        unique_key='STYLE'
    )
}}

WITH upcoming_category_cte as (
    SELECT  
            STYLE,
            REPLACE(CATEGORY_ID, 'mixed|', 'shop|' ) AS REPLACED_CATEGORY_ID,
            split(REPLACED_CATEGORY_ID, '|') as CATEGORY_ARRAY,
            ARRAY_SIZE(CATEGORY_ARRAY) AS CAT_ARRAY_SIZE,
            CASE WHEN CAT_ARRAY_SIZE > 2 THEN 
            {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.refine_id(REPLACED_CATEGORY_ID) ELSE REPLACED_CATEGORY_ID END as REFINED_CATEGORY_ID,
    FROM {{ ref('int_sfcc__fa_upcoming_category_export_raw') }}
    WHERE (CATEGORY_ID not like '%b-%' AND CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID not like '%-2')
)
, stg_categories as (
    SELECT STYLE, CATEGORY_ID
    FROM {{ ref('int_sfcc__fa_upcoming_category_export_raw') }}
    WHERE CATEGORY_ID like '%categories%'
    QUALIFY ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY LENGTH(CATEGORY_ID) DESC) = 1
)
, int_categories as (
    SELECT cexport1.STYLE -- style in file
            , cexport1.REPLACED_CATEGORY_ID AS CATEGORY_ID
            , cexport1.REFINED_CATEGORY_ID
    FROM upcoming_category_cte cexport1
    LEFT OUTER JOIN stg_categories c1 on
    cexport1.STYLE = c1.STYLE
)
select DISTINCT
        STYLE, CATEGORY_ID, REFINED_CATEGORY_ID, null AS CANONICAL_CATEGORY_ID
from int_categories