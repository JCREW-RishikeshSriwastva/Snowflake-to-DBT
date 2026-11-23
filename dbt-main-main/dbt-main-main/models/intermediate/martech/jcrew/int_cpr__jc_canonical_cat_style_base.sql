-- implements pdp-links-base-jc.tsv for use in BazzarVoice feed
-- need 2 attributes, one encodes_entities, other uses slugify function to adjust column
-- logic below needs mdification to build short_desc (produces 2 columns)
-- first col useful for web display
-- second column has space between words replaced with dash
-- validated a few against results on cms box and seems to match.
{{
    config(
        materialized='table',
        unique_key='STYLE',
        pre_hook='{{ create_canonical_cat_style_functions() }}'
    )
}}

WITH source_canonical_cat_cte as (
    SELECT *
    FROM {{ ref('int_cpr__jc_canonical_cat_style') }}
--    where style = 'N6904'
)
, source_style_attributes_cte as (
    SELECT STYLE
        , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
          {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
          {% else %} {{ target.database }}.{{ target.schema }}
          {% endif %}.html_encode(SHORT_DESCRIPTION) AS ENCODED_SHORT_DESC
        , REPLACE(REPLACE(LOWER(ENCODED_SHORT_DESC),'&amp;',''), '  ', ' ')  AS SHORT_DESCRIPTION
        , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
          {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
          {% else %} {{ target.database }}.{{ target.schema }}
          {% endif %}.slugify(SHORT_DESCRIPTION) AS SLUGIFY_SHORT_DESC
        , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
          {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
          {% else %} {{ target.database }}.{{ target.schema }}
          {% endif %}.html_encode(LONG_DESCRIPTION) AS LONG_DESCRIPTION
    FROM {{ ref('int_cpr__jc_style_attributes') }}
    WHERE IS_STYLE = 'Y'
)

SELECT scc1.*
        , ssa1.SHORT_DESCRIPTION
        , ssa1.SLUGIFY_SHORT_DESC
        , 'https://www.jcrew.com/p/' || COALESCE(REPLACE(COMBINED_CANONICAL_CATEGORY_ID, '|', '/'),'') || '/' || SLUGIFY_SHORT_DESC || '/' || scc1.STYLE AS CANONICAL_URL
        , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
          {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
          {% else %} {{ target.database }}.{{ target.schema }}
          {% endif %}.remove_special_chars(ssa1.SHORT_DESCRIPTION) AS STYLE_TITLE
        , ssa1.LONG_DESCRIPTION
FROM source_canonical_cat_cte scc1
LEFT OUTER JOIN source_style_attributes_cte ssa1
ON scc1.STYLE = ssa1.STYLE
AND ssa1.SHORT_DESCRIPTION IS NOT NULL