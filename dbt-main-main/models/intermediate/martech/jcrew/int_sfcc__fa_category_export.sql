{{
    config(
        materialized='table'
    )
}}

WITH jcrew_category_export AS (
    select CATEGORY_ID
            ,PRODUCT_ID
            ,STYLE
    from {{ ref('stg_sfcc__fa_category_export') }}
    where CATEGORY_ID is not null
    and (CATEGORY_ID ilike '%|categories|%'
    or CATEGORY_ID ilike '%mixed|%'
    or CATEGORY_ID ilike '%|features|%')
)

SELECT * FROM jcrew_category_export