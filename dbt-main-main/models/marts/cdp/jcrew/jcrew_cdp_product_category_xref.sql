
{{
    config(
        materialized='table',
        unique_key='product_category_xref_id'
    )
}}
SELECT * FROM {{ ref('int_cdp__jc_product_category_xref') }}