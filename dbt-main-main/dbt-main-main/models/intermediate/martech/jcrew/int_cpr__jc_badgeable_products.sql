{{
    config(
        materialized='table',
        unique_key = 'PRODUCT_CODE'
    )
}}

with source_cte as (
    SELECT PRODUCT_CODE
        ,IFF(coalesce(CURATED_BADGE,'') = '', false, true) AS IS_CURATED
        ,IFF(coalesce(NEW_STYLE_BADGE,'') = '', false, true) AS IS_NEW_STYLE
        ,IFF(coalesce(NEW_COLOR_BADGE,'') = '', false, true ) AS IS_NEW_COLOR
        ,IFF(coalesce(BEST_SELLER_BADGE,'') = '', false, true ) AS IS_BEST_SELLER
        ,IFF(coalesce(TOP_RATED_BADGE, '') = '', false, true ) AS IS_TOP_RATED
        ,IFF(coalesce(NEW_TO_SALE_BADGE, '') = '', false, true ) AS IS_NEW_TO_SALE
        ,IFF(coalesce(FURTHER_REDUCED_BADGE, '') = '', false, true ) AS IS_FURTHER_REDUCED
        ,IFF(coalesce(NEW_LAST_2_WEEKS, '') = '' , false, true ) AS IS_NEW_LAST_2_WEEKS
        ,IFF(coalesce(NEW_LAST_4_WEEKS, '') = '', false, true) AS IS_NEW_LAST_4_WEEKS
    FROM {{ ref('stg_cpr__jc_badgeable_products') }}
)
select 
    *
from source_cte