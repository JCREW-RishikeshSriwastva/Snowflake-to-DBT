{{
    config(
        materialized='table',
        unique_key='STYLE',
        pre_hook='{{ create_canonical_cat_style_functions() }}'
    )
}}

WITH source_mixed_cte as (
    SELECT len(STYLE)
            ,CASE WHEN len(STYLE) = 4 then '0' || STYLE ELSE STYLE END as STYLE
            ,REPLACE('https://factory.jcrew.com/p/' || STYLE, '|', '/' ) AS CANONICAL_URL            
    FROM {{ ref('int_sfcc__fa_mixed') }}
)
, source_style_attributes_cte as (
    SELECT STYLE
        , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
          {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
          {% else %} {{ target.database }}.{{ target.schema }}
          {% endif %}.remove_special_chars(SHORT_DESCRIPTION) AS STYLE_TITLE
        , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
          {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
          {% else %} {{ target.database }}.{{ target.schema }}
          {% endif %}.remove_special_chars(LONG_DESCRIPTION) AS LONG_DESCRIPTION
    FROM {{ ref('int_cpr__jc_style_attributes') }}
    WHERE IS_STYLE = 'Y'
)
SELECT sjcm1.*
        ,ssa1.STYLE_TITLE
        ,ssa1.LONG_DESCRIPTION
FROM source_mixed_cte sjcm1
INNER JOIN source_style_attributes_cte ssa1
ON sjcm1.STYLE = ssa1.STYLE