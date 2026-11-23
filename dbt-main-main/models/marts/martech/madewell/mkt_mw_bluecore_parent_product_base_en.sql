{{
    config(
        materialized='table',
        unique_key='style_color'
    )
}}

WITH
mw_product_product_url AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        LEFT(link, POSITION('?' IN link)-1) || '?' || REGEXP_SUBSTR(link,'ccode=[^&]*') AS url,
        ROW_NUMBER() OVER (PARTITION BY item_group_id||'_'||color_cd ORDER BY LENGTH(link) DESC) AS row_num
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE ID NOT IN ('99101566093','99101776410') -- Excluded GCs
),

mw_product_image_url AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        image_link,
        ROW_NUMBER() OVER (PARTITION BY item_group_id||'_'||color_cd ORDER BY LENGTH(image_link) DESC) AS row_num
    FROM {{ ref('mkt_mw_product_base_en') }}
),

mw_product_title AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        title,
        ROW_NUMBER() OVER (PARTITION BY item_group_id||'_'||color_cd ORDER BY LENGTH(title) DESC) AS row_num
    FROM {{ ref('mkt_mw_product_base_en') }}
),

mw_product_base AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        price,
        sale_price,
        id
    FROM {{ ref('mkt_mw_product_base_en') }}
),

stg_mw_web_inventory AS (
    SELECT
        sku,
        CASE 
            WHEN enable_rtl='Y' THEN sellable_oh_qty+sellable_oh_rtl
            ELSE sellable_oh_qty
        END as inv
    FROM {{ ref('stg_mif__mw_web_inv') }}
),

stg_mw_sku AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_sku') }}
),

mw_bluecore_product_base AS (
    SELECT
        base.style_color,
        img_url.image_link AS image_url,
        product_url.url,
        MAX(base.price) AS price,
        MIN(base.sale_price) AS sale_price,
        title,
        SUM(inv) AS inventory
    FROM mw_product_base base
    INNER JOIN stg_mw_web_inventory inv ON base.id=inv.sku
    INNER JOIN stg_mw_sku sku on base.id=sku.ean_upc
    LEFT JOIN mw_product_product_url product_url ON base.style_color=product_url.style_color
    LEFT JOIN mw_product_image_url img_url ON base.style_color=img_url.style_color
    LEFT JOIN mw_product_title product_title ON base.style_color=product_title.style_color
    WHERE base.style_color IS NOT NULL
    AND product_url.row_num=1
    AND img_url.row_num=1
    AND product_title.row_num=1
    GROUP BY 1,2,3,6
)

SELECT * FROM mw_bluecore_product_base