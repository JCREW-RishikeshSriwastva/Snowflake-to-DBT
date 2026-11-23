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

int_mif_mw_style_inv_temp AS (
    SELECT 
        sku,
        product, --style
        CASE enable_rtl
           WHEN 'Y' THEN sellable_oh_qty + sellable_oh_rtl
           ELSE sellable_oh_qty
        END sellable_oh_us, --oh
	    sellable_oh_qty sellable_oh_intl, --oh_intl
        sellable_oo_qty, --oo
        sellable_br_qty, --br
	    'A', --status
        js.size_desc, --size
        js.variant, --variant
        po_date, -- po_date
	    br_flag --br_flag
    FROM stg_mif_web_inv
    INNER JOIN stg_mif_sku js ON js.ean_upc = sku
    ORDER BY product, sellable_oh_us desc, sku
),

int_mif_mw_style_inv AS (
    SELECT
        PRODUCT AS STYLE,
        SUM(sellable_oh_us) AS ON_HAND_QTY,
        SUM(sellable_oo_qty) AS ON_ORDER_QTY,
        SUM(sellable_oh_intl) AS ON_HAND_INTL_QTY
    FROM int_mif_mw_style_inv_temp
    GROUP BY PRODUCT
)

SELECT * FROM int_mif_mw_style_inv