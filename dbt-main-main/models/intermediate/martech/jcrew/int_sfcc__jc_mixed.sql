WITH jcrew_category_export AS (
    select DISTINCT 
            CATEGORY_ID
            ,STYLE
    from {{ ref('stg_sfcc__jc_category_export') }}
    where CATEGORY_ID ilike '%mixed|%'
)

SELECT * FROM jcrew_category_export