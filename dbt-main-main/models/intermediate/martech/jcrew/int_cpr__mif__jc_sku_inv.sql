{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH 
jc_web_inventory_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__jc_product_inventory') }}
),

jc_sku_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_sku') }}
),

jc_style_count AS (
    SELECT STYLE,COUNT(DISTINCT SIZE_DESC) AS SIZE_COUNT
    FROM {{ ref('stg_cpr__jc_sku') }}
    GROUP BY STYLE
),

jc_sku_availibility AS (
    SELECT
        inv.SKU,
        PRODUCT as STYLE,
        CASE ENABLE_RTL
            WHEN 'Y' THEN SELLABLE_OH_QTY + SELLABLE_OH_RTL
            ELSE SELLABLE_OH_QTY
        END AS OH, --sellable_oh_us
        SELLABLE_OH_QTY AS SELLABLE_OH_INTL,
        SELLABLE_OO_QTY AS OO, --sellable_oo_qty
        SELLABLE_BR_QTY,
        'A' AS STATUS_CD,
        SIZE_DESC,
        TO_CHAR(PO_DATE,'DD-MON-YY') AS PO_DATE,
        BR_FLAG,
        CASE
            WHEN OH>0 THEN 'Y'
            ELSE 'N'
        END AS IS_AVAILABLE,
        CASE
            WHEN OH<=0 AND SELLABLE_OO_QTY>0 THEN 'Y'
            ELSE 'N'
        END AS IS_BACKORDERED,
        INIT_INVENTORY_RCV_DATE,
        CASE
            WHEN ENABLE_RTL='Y' and SELLABLE_OH_QTY + SELLABLE_OH_RTL !=0 THEN 'in stock'
            WHEN SELLABLE_OH_QTY !=0 THEN 'in stock'
            WHEN SELLABLE_OO_QTY !=0 THEN 'preorder'
            ELSE 'out of stock'
        END US_AVAILABILITY,
        CASE
            WHEN SELLABLE_OH_QTY !=0 THEN 'in stock'
            WHEN SELLABLE_OO_QTY !=0 THEN 'preorder'
            ELSE 'out of stock'
        END INTL_AVAILABILITY,
        SIZE_COUNT
    FROM 
        jc_web_inventory_raw inv
        LEFT JOIN jc_sku_raw js ON js.SKU=inv.SKU
        LEFT JOIN jc_style_count sty_cnt ON inv.product=sty_cnt.STYLE
    ORDER BY PRODUCT,OH DESC, SKU
)

SELECT * FROM jc_sku_availibility