{{
    config(
        materialized='table'
    )
}}

WITH source_cte AS (
    SELECT *
    FROM {{ ref('int_sfcc__fa_category_top_nav_bv') }}
)
, source_prod_hier_cte AS (

    SELECT DISTINCT DEPT
            ,CATEGORY_EXT_ID_DEPT_XML
    FROM {{ ref('int_cpr__jc_product_hierarchy_bv') }}

) 
SELECT CAT_LINK                 AS CATEGORY
        ,CAT_LINK_XML           AS CATEGORY_XML
        ,1                      AS FILE_ORDER
FROM source_cte
union all
SELECT DEPT                     AS CATEGORY
    , CATEGORY_EXT_ID_DEPT_XML  AS CATEGORY_XML
    , 2                         AS FILE_ORDER
FROM source_prod_hier_cte