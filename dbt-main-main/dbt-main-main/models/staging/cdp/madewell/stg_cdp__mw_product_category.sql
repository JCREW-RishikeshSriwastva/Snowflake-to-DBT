{{
    config(
        materialized='view',
        unique_key='product_category_id',
        tags=['cdp_product','cdp']
    )
}}
WITH
product_category_raw AS (
    SELECT * FROM {{ source('src_cdp_raw','productcategory_mw') }}
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourcecategorynumber ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
)

SELECT
    sourcecategorynumber AS product_category_id,
    name AS product_category_name,
    levelname AS level_name,
    hierarchytype AS hierarchy_type,
    sourceparentcategorynumber AS parent_category_id,
    ingested_datetime AS last_updated_datetime
    FROM
product_category_raw