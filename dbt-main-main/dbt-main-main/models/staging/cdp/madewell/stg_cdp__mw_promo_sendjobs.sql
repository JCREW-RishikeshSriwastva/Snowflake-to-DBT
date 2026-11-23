{{
    config(
        materialized='view',
        unique_key='promotion_id'
    )
}}

WITH
sfmc_sendjobs AS (
    SELECT * FROM {{ source('src_cdp_raw','mw_sendjobs') }}
    QUALIFY
        ROW_NUMBER() OVER (PARTITION BY sendid ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST)
        = 1
),

refined_sfmc AS (
    SELECT
        sendid AS promotion_id,
        NULL AS level_1_code,
        NULL AS level_1_name,
        NULL AS level_2_code,
        NULL AS level_2_name,
        sendid AS level_3_code,
        emailname AS level_3_name,
        NULL AS level_4_code,
        NULL AS level_4_name,
        subject AS level_5_code,
        subject AS level_5_name,
        sendid AS campaign_id,
        emailname AS campaign_name,
        ingested_datetime AS last_updated_datetime
    FROM
        sfmc_sendjobs
)

SELECT * FROM refined_sfmc
