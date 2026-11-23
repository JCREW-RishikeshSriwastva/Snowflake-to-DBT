{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH
stg_sfcc_mw_product AS (
    SELECT
        ID,
        ITEM_GROUP_ID,
        FAMILY_ID
    FROM {{ ref('stg_sfcc__mw_product') }}
    WHERE ID LIKE '99%' AND LENGTH(ID) = 11
),

int_us_price AS (
    SELECT
        SKU,
        LIST_PRICE,
        CURR_PRICE
    FROM {{ ref('int_mif__mw_us_price') }}
),

int_style_price_range AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        MAX(LIST_PRICE) AS MAX_LIST_PRICE,
        MIN(CURR_PRICE) AS MIN_CURR_PRICE
    FROM stg_sfcc_mw_product product
    LEFT JOIN int_us_price price on product.ID=price.SKU
    GROUP BY ITEM_GROUP_ID
),

int_family_price_range AS (
    SELECT
        FAMILY_ID AS STYLE,
        MAX(LIST_PRICE) AS MAX_LIST_PRICE,
        MIN(CURR_PRICE) AS MIN_CURR_PRICE
    FROM stg_sfcc_mw_product product
    LEFT JOIN int_us_price price on product.ID=price.SKU
    GROUP BY FAMILY_ID
),

int_style_family_price_range AS (
    SELECT *
    FROM int_family_price_range
    UNION ALL
    SELECT *
    FROM int_style_price_range
    WHERE NOT EXISTS (
        SELECT 1 FROM int_family_price_range WHERE int_family_price_range.STYLE=int_style_price_range.STYLE
    )
)

SELECT * FROM int_style_family_price_range WHERE STYLE IS NOT NULL