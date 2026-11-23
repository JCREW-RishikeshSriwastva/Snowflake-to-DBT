{{
    config(
        materialized='table',
        unique_key='product_category_id',
        tags=['cdp_product','cdp']
    )
}}
WITH
preprocessing_product_category AS (
    SELECT * FROM {{ ref('stg_cdp__jc_product_category')  }}
),

division AS (
    SELECT * FROM preprocessing_product_category WHERE level_name = 'DIVISION'
),

product_line AS (
    SELECT * FROM preprocessing_product_category WHERE level_name = 'LINE'
),

department AS (
    SELECT * FROM preprocessing_product_category WHERE level_name = 'DEPARTMENT'
),

product_class AS (
    SELECT * FROM preprocessing_product_category WHERE level_name = 'CLASS'
),

sub_class AS (
    SELECT * FROM preprocessing_product_category WHERE level_name = 'SUBCLASS'
)

SELECT
    sub_class.product_category_id,
    sub_class.product_category_name,
    division.product_category_id AS level_1_code,
    division.product_category_name AS level_1_name,
    product_line.product_category_id AS level_2_code,
    product_line.product_category_name AS level_2_name,
    department.product_category_id AS level_3_code,
    department.product_category_name AS level_3_name,
    product_class.product_category_id AS level_4_code,
    product_class.product_category_name AS level_4_name,
    sub_class.product_category_id AS level_5_code,
    sub_class.product_category_name AS level_5_name,
    sub_class.last_updated_datetime
FROM
    sub_class
LEFT JOIN
    product_class ON sub_class.parent_category_id = product_class.product_category_id
LEFT JOIN
    department ON product_class.parent_category_id = department.product_category_id
LEFT JOIN
    product_line ON department.parent_category_id = product_line.product_category_id
LEFT JOIN
    division ON product_line.parent_category_id = division.product_category_id
