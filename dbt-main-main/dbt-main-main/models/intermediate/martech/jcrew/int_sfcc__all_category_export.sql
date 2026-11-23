{{
    config(
        materialized='table'
    )
}}

WITH
jcrew_category_export AS (
    select CATEGORY_ID
            ,PRODUCT_ID
            ,'JCREW' AS FILE
    from {{ ref('stg_sfcc__jc_category_export') }}
    where CATEGORY_ID is not null
    and PRODUCT_ID is not null
),

jcrew_preview_category_export AS (
    select CATEGORY_ID
            ,PRODUCT_ID
            ,'JCREW_PREVIEW' AS FILE
    from {{ ref('stg_sfcc__jc_upcoming_category_export') }}
    where CATEGORY_ID is not null
    and PRODUCT_ID is not null
),

factory_category_export AS (
    select CATEGORY_ID
            ,PRODUCT_ID
            ,'FACTORY' AS FILE
    from {{ ref('stg_sfcc__fa_category_export') }}
    where CATEGORY_ID is not null
    and PRODUCT_ID is not null
),

factory_preview_category_export AS (
    select CATEGORY_ID
            ,PRODUCT_ID
            ,'FACTORY_PREVIEW' AS FILE
    from {{ ref('stg_sfcc__fa_upcoming_category_export') }}
    where CATEGORY_ID is not null
    and PRODUCT_ID is not null
),

all_category_export AS (
    select *
    from jcrew_category_export
    union 
    select *
    from jcrew_preview_category_export
    union 
    select *
    from factory_category_export
    union 
    select *
    from factory_preview_category_export
)

SELECT * FROM all_category_export