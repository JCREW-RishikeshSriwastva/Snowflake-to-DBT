{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH
stg_mif_web_inv AS (
    SELECT *
    FROM {{ ref("stg_mif__mw_web_inv") }}
),

stg_mif_sku AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_sku') }} 
),

stg_mif_style_count AS (
    SELECT STYLE,COUNT(DISTINCT SIZE_DESC) AS SIZE_COUNT
    FROM {{ ref('stg_mif__mw_sku') }}
    GROUP BY STYLE
),

int_mif_mw_sku_inv AS (
    SELECT
        inv.SKU,
        inv.PRODUCT AS STYLE,
        CASE
            WHEN enable_rtl='Y' and sellable_oh_qty + sellable_oh_rtl !=0 THEN 'in stock'
            WHEN sellable_oh_qty !=0 THEN 'in stock'
            WHEN sellable_oo_qty !=0 THEN 'preorder'
            ELSE 'out of stock'
        END US_AVAILABILITY,
        CASE
            WHEN sellable_oh_qty !=0 THEN 'in stock'
            WHEN sellable_oo_qty !=0 THEN 'preorder'
            ELSE 'out of stock'
        END INTL_AVAILABILITY,
        CASE
            WHEN enable_rtl='Y' THEN sellable_oh_qty+sellable_oh_rtl
            ELSE sellable_oh_qty
        END SELLABLE_OH_US,
        SELLABLE_OH_QTY AS SELLABLE_OH_INTL,
        SELLABLE_OO_QTY,
        SELLABLE_BR_QTY,
        'A' AS STATUS_CD,
        sku.SIZE_DESC,
        sku.VARIANT,
        TO_CHAR(PO_DATE, 'DD-MON-YY') AS PO_DATE,
        BR_FLAG,
        CASE
            WHEN SELLABLE_OH_US>0 THEN 'Y'
            ELSE 'N'
        END AS IS_AVAILABLE,
        CASE
            WHEN SELLABLE_OH_US<=0 AND SELLABLE_OO_QTY>0 THEN 'Y'
            ELSE 'N'
        END AS IS_BACKORDERED,
        INIT_INVENTORY_RCV_DATE,
        sku.color_cd AS COLOR_CD,
        SIZE_COUNT
    FROM stg_mif_web_inv inv
    LEFT JOIN stg_mif_sku sku ON sku.EAN_UPC=inv.sku
    LEFT JOIN stg_mif_style_count cnt ON sku.STYLE=cnt.STYLE
    ORDER BY product, sku
)

SELECT * FROM int_mif_mw_sku_inv