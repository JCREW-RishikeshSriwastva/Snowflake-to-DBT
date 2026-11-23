{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH 
stg_jc_bv_reviews AS (
    SELECT 
       ratings.PRODUCT_CODE AS STYLE,
       ratings.AVERAGE_USER_RATING,
       ratings.TOTAL_REVIEWS
    FROM {{ ref('stg_mif__jc_bv_ratings') }} ratings
    
)

SELECT * FROM stg_jc_bv_reviews
