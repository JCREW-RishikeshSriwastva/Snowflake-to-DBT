{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH int_sku_inventory AS (
    SELECT *
    FROM {{ ref('int_mif__mw_sku_inv') }}
),

mw_inv_info AS (
    SELECT
        SKU,
        SELLABLE_OH_US AS OH,
        SELLABLE_OO_QTY AS OO,
        inv.STYLE,
        SIZE_DESC AS SIZE,
        SIZE_COUNT AS COUNT,
        NVL(PO_DATE,'') AS PO_DATE,
        CASE
            WHEN NVL(BR_FLAG,'')= 'N' THEN FALSE
            WHEN NVL(BR_FLAG,'')= 'N' THEN TRUE
            ELSE NULL
        END AS BR_FLAG
    FROM int_sku_inventory inv
)

SELECT * FROM mw_inv_info