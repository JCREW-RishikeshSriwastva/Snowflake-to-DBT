{{
    config(
        materialized='table',
        unique_key='STYLE',
    )
}}

WITH int_canonical_cat_cte AS (
    SELECT STYLE, STYLE_TITLE, LONG_DESCRIPTION, CANONICAL_URL
    FROM {{ ref('int_cpr__fa_canonical_cat_style_base') }}
    WHERE ((CANONICAL_URL ilike '%/categories/%') OR ((CANONICAL_URL NOT ilike '%/features/%')))
    -- contains categories or not contains features - in separate model
)
, int_jc_cat_mixed AS (
    SELECT cem1.STYLE
            , cem1.STYLE_TITLE
            , cem1.LONG_DESCRIPTION
            , cem1.CANONICAL_URL
    FROM {{ ref('int_sfcc__fa_category_export_mixed') }} cem1
    WHERE NOT EXISTS(SELECT 1 FROM int_canonical_cat_cte ccc1 where ccc1.STYLE = cem1.STYLE )
)
SELECT ccc1.STYLE
        , COALESCE(ccc1.STYLE_TITLE, '') AS STYLE_TITLE
        , ccc1.LONG_DESCRIPTION
        , ccc1.CANONICAL_URL
from int_canonical_cat_cte ccc1
UNION ALL 
SELECT jcm1.STYLE
        , COALESCE(jcm1.STYLE_TITLE, '') AS STYLE_TITLE
        , jcm1.LONG_DESCRIPTION
        , jcm1.CANONICAL_URL
FROM int_jc_cat_mixed jcm1
