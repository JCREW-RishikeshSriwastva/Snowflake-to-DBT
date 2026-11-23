{{
    config(
        materialized='view',
        unique_key='promotion_id'
    )
}}

WITH
promotion_raw AS (
    SELECT * FROM {{ source('src_cdp_raw','promo_jc') }}
    WHERE id IS NOT NULL
    QUALIFY
        ROW_NUMBER() OVER (PARTITION BY id ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST) = 1
),

refined_promo AS (
    SELECT
        id AS promotion_id,
        'PROMOTION' AS level_1_code,
        'PROMOTION' AS level_1_name,
        NULL AS level_2_code,
        NULL AS level_2_name,
        level1code AS level_3_code,
        level1name AS level_3_name,
        NULL AS level_4_code,
        NULL AS level_4_name,
        level1name AS level_5_code,
        level1name AS level_5_name,
        id AS campaign_id,
        level1name AS campaign_name,
        ingested_datetime AS last_updated_datetime
    FROM
        promotion_raw
    
)

SELECT * FROM refined_promo