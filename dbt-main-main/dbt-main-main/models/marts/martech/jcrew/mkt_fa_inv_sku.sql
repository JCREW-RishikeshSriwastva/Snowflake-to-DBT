{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH int_sku_inventory AS (
    SELECT *
    FROM {{ ref('int_cpr__mif__jc_sku_inv') }}
),

int_style_hierarchy_jc_raw AS (
    SELECT STYLE,BRAND
    FROM {{ ref('int_cpr__jc_product_hierarchy') }}
    WHERE BRAND='FA'
),

mw_inv_info AS (
    SELECT
        SKU,
        OH,
        OO,
        A.STYLE,
        SIZE_DESC AS SIZE,
        SIZE_COUNT AS COUNT,
        NVL(PO_DATE,'') AS PO_DATE,
        CASE
            WHEN NVL(BR_FLAG,'')= 'N' THEN FALSE
            WHEN NVL(BR_FLAG,'')= 'N' THEN TRUE
            ELSE NULL
        END AS BR_FLAG
    FROM int_sku_inventory A
    INNER JOIN int_style_hierarchy_jc_raw B ON A.STYLE=B.STYLE
)

SELECT * FROM mw_inv_info