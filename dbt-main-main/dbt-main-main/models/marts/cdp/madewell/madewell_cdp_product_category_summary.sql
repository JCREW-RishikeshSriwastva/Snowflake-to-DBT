{{
    config(
        materialized='table',
        tags=['cdp_product','cdp']
    )
}}

SELECT 
    product_category_id,
    product_category_name,
    level_1_code AS division_code,
    level_1_name as division_name,
    level_2_code as line_code,
    level_2_name as line_name,
    level_3_code as department_code,
    level_3_name as department_name,
    level_4_code as class_code,
    level_4_name as class_name,
    level_5_code as subclass_code,
    level_5_name as subclass_name,
    last_updated_datetime
FROM 
    {{ ref('int_cdp__mw_product_category') }}
WHERE 
    division_code IS NOT NULL
    AND line_code IS NOT NULL 
    AND department_code IS NOT NULL
    AND class_code IS NOT NULL