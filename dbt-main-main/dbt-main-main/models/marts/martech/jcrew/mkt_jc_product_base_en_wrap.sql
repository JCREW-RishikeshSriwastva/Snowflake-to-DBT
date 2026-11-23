{{
  config(
    materialized = 'table',
    unique_key='SKU'
    )
}}

with source_cte as (
    SELECT  a1.SKU, a1.TITLE, a1.DESC, a1.COLOR, a1.PRICE, a1.SALE, a1.GENDER2, a1.OH
            , a1.ITEM_GROUP_ID, a1.LINK
            , CASE WHEN a1.IS_PROMO = 'no' THEN 'N' ELSE 'Y' END AS IS_PROMO
            , a1.AVAILABILITY, a1.IS_BACKORDERED
            , a1.RELEASE_DATE, a1.STYLED_WITH, a1.STYLED_WITH_BASE
            , CASE WHEN a1.EXCLUDE_PROMO = true THEN 'Y' ELSE 'N' END AS EXCLUDE_PROMO
            , a1.IS_SUSTAINABLE
            , a1.IS_FAIRTRADE, a1.IS_ORGANIC, a1.IS_RECYCLED, a1.COST, a1.COLOR_CD, a1.SIZE
            , CASE WHEN a1.IS_FINAL_SALE = true THEN 'Y' ELSE 'N' END AS IS_FINAL_SALE
            , a1.BASE_STYLE
            , a1.INVENTORY_DEBUT_DATE
            , bp1.PRODUCT_CODE, bp1.IS_CURATED, bp1.IS_NEW_STYLE, bp1.IS_NEW_COLOR, bp1.IS_BEST_SELLER
            , bp1.IS_TOP_RATED, bp1.IS_NEW_TO_SALE, bp1.IS_FURTHER_REDUCED, bp1.IS_NEW_LAST_2_WEEKS, bp1.IS_NEW_LAST_4_WEEKS
            , b1.ITEM_TITLE
            , CASE WHEN a1.BASE_STYLE = a1.ITEM_GROUP_ID THEN 'Y' ELSE 'N' END AS BASE_MATCH_ITEM_GROUP_ID
            , CASE WHEN BASE_MATCH_ITEM_GROUP_ID = 'Y' THEN a1.TITLE ELSE b1.ITEM_TITLE END AS BASE_STYLE_TITLE

            --, a1.*
            --, bp1.*
    FROM {{ ref('mkt_jc_product_base_en') }} a1
    LEFT OUTER JOIN {{ ref('int_cpr__jc_badgeable_products') }} bp1
    ON a1.SKU = bp1.PRODUCT_CODE
    LEFT OUTER JOIN (
        SELECT STYLE, len(STYLE) AS LEN_STYLE, 
                    {{html_entity_decode('SHORT_DESCRIPTION')}} AS ITEM_TITLE
        FROM {{ ref('int_cpr__jc_style_attributes') }}
        WHERE LEN_STYLE = 5
    ) b1
    on a1.ITEM_GROUP_ID = b1.STYLE
)
SELECT *
FROM source_cte