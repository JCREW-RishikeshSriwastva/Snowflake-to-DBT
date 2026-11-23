{{
    config(
        materialized='table'
    )
}}

WITH source_cte as (
    SELECT *
    FROM {{ ref('stg_sfcc__jc_category_top_only') }}
    WHERE LEVEL != 'top-nav-only'
)
SELECT LINK
        ,'https://www.jcrew.com' || LINK as CAT_LINK
        ,'<Category><CategoryPageUrl>' || CAT_LINK || '</CategoryPageUrl></Category>' AS CAT_LINK_XML
        , 1 as HASH_CAT -- maybe not need. just following logic in BV.pl file
FROM source_cte