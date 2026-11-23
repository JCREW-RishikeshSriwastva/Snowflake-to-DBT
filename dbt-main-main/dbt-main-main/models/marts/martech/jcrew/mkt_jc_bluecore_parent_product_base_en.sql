{{
    config(
        materialized='table',
        unique_key='style_color'
    )
}}

WITH
jc_product_product_url AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        LEFT(link, POSITION('?' IN link)-1) || '?' || REGEXP_SUBSTR(link,'color_name=[^&]*') AS url,
        ROW_NUMBER() OVER (PARTITION BY item_group_id||'_'||color_cd ORDER BY LENGTH(link) DESC) AS row_num
    FROM {{ ref('mkt_jc_product_base_en') }}
),

jc_product_image_url AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        image_link,
        ROW_NUMBER() OVER (PARTITION BY item_group_id||'_'||color_cd ORDER BY LENGTH(image_link) DESC) AS row_num
    FROM {{ ref('mkt_jc_product_base_en') }}
),

jc_product_title AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        title,
        ROW_NUMBER() OVER (PARTITION BY item_group_id||'_'||color_cd ORDER BY LENGTH(title) DESC) AS row_num
    FROM {{ ref('mkt_jc_product_base_en') }}
),

jc_product_base AS (
    SELECT
        item_group_id||'_'||color_cd as style_color,
        price,
        sale AS sale_price,
        sku AS id
    FROM {{ ref('mkt_jc_product_base_en') }}
),

stg_jc_web_inventory AS (
    SELECT
        sku,
        CASE 
            WHEN enable_rtl='Y' THEN sellable_oh_qty+sellable_oh_rtl
            ELSE sellable_oh_qty
        END as inv
    FROM {{ ref('stg_mif__jc_product_inventory') }}
),

stg_jc_sku AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_sku') }}
),

jc_bluecore_product_base AS (
    SELECT
        base.style_color,
        img_url.image_link AS image_url,
        product_url.url,
        MAX(base.price) AS price,
        MIN(base.sale_price) AS sale_price,
        title,
        SUM(inv) AS inventory
    FROM jc_product_base base
    INNER JOIN stg_jc_web_inventory inv ON base.id=inv.sku
    INNER JOIN stg_jc_sku sku on base.id=sku.sku
    LEFT JOIN jc_product_product_url product_url ON base.style_color=product_url.style_color
    LEFT JOIN jc_product_image_url img_url ON base.style_color=img_url.style_color
    LEFT JOIN jc_product_title product_title ON base.style_color=product_title.style_color
    WHERE base.style_color IS NOT NULL
    AND product_url.row_num=1
    AND img_url.row_num=1
    AND product_title.row_num=1
    GROUP BY 1,2,3,6
)

SELECT * FROM jc_bluecore_product_base