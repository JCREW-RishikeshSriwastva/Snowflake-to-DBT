{{
    config(
        materialized='table',
        pre_hook='{{ create_refine_id_function() }}'
    )
}}
WITH source_category_extract as (
    SELECT PRODUCT_ID   
            ,DEFAULT_CATEGORY_ID
            ,replace(DEFAULT_CATEGORY_ID,'~','|') AS CANONICAL_CATEGORY_ID
            ,split(CANONICAL_CATEGORY_ID, '|') as CAN_ARRAY
            ,ARRAY_SIZE(CAN_ARRAY)-1 as NUM_DELIMITERS
            ,CASE WHEN CANONICAL_CATEGORY_ID ilike '%features%' THEN 'Y' ELSE 'N' END AS CAT_CONTAINS_FEATURES
            ,CASE WHEN CANONICAL_CATEGORY_ID ilike '%categories%' THEN 'Y' ELSE 'N' END AS CAT_CONTAINS_CATEGORIES
            ,CASE WHEN CAT_CONTAINS_FEATURES = 'Y' AND NUM_DELIMITERS >= 2 THEN GET(CAN_ARRAY,2)::varchar 
                  WHEN CAT_CONTAINS_CATEGORIES = 'Y' AND NUM_DELIMITERS >= 3 THEN GET(CAN_ARRAY,3)::varchar
            ELSE NULL END AS BC_CAT            
            ,CASE WHEN CAT_CONTAINS_FEATURES = 'Y' AND NUM_DELIMITERS = 3 THEN GET(CAN_ARRAY,3)::varchar 
                  WHEN CAT_CONTAINS_CATEGORIES = 'Y' AND NUM_DELIMITERS >= 4 THEN GET(CAN_ARRAY,4)::varchar
            ELSE NULL END AS BC_SUBCAT
            ,DEFAULT_CATEGORY_ID_OVERRIDE
            ,FAMILY_ID
    FROM {{ ref('stg_sfcc__jc_category_extract') }} 
)
, stg_sfcc_category_export AS (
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
    FROM {{ ref('int_sfcc__jc_category_export') }}
    WHERE (CATEGORY_ID not like '%b-%' OR CATEGORY_ID not like '%badging-icons%' AND CATEGORY_ID NOT like '%-2')
    --and style = 'N6904'
)
, stg_categories as (
    SELECT STYLE, CATEGORY_ID
    FROM {{ ref('int_sfcc__jc_category_export') }}
    WHERE CATEGORY_ID like '%categories%'
    QUALIFY ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY LENGTH(CATEGORY_ID) DESC) = 1
    
)
, int_categories as (
    SELECT cexport1.STYLE -- style in file
            , cexport1.REPLACED_CATEGORY_ID AS CATEGORY_ID
            , cexport1.REFINED_CATEGORY_ID
            , ce1.PRODUCT_ID
            , ce1.CANONICAL_CATEGORY_ID
            , coalesce(ce1.CANONICAL_CATEGORY_ID,c1.CATEGORY_ID ) AS COMBINED_CANONICAL_CATEGORY_ID
            , ARRAY_SIZE(SPLIT(COMBINED_CANONICAL_CATEGORY_ID,'|')) AS COMBINED_CANONICAL_CAT_ARRAY_SIZE
            , CASE WHEN COMBINED_CANONICAL_CAT_ARRAY_SIZE > 2 THEN 
                {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
                {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
                {% else %} {{ target.database }}.{{ target.schema }}
                {% endif %}.refine_id(COMBINED_CANONICAL_CATEGORY_ID) ELSE COMBINED_CANONICAL_CATEGORY_ID END 
                AS REFINED_COMBINED_CANONICAL_CATEGORY_ID
            , ce1.CAN_ARRAY
            , ce1.BC_CAT
            , ce1.BC_SUBCAT
            , c1.CATEGORY_ID AS C1_CAT_ID
    FROM stg_sfcc_category_export cexport1
    LEFT OUTER JOIN source_category_extract ce1
    on cexport1.STYLE = ce1.PRODUCT_ID
    LEFT OUTER JOIN stg_categories c1 on
    cexport1.STYLE = c1.STYLE
)
select DISTINCT
        STYLE, CATEGORY_ID, REFINED_CATEGORY_ID, CANONICAL_CATEGORY_ID
        , COMBINED_CANONICAL_CATEGORY_ID, REFINED_COMBINED_CANONICAL_CATEGORY_ID
        , BC_CAT, BC_SUBCAT
from int_categories
