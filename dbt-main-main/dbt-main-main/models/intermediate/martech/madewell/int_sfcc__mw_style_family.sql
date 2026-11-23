{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
stg_sfcc_mw_style_family AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        FAMILY_ID,
        ROW_NUMBER() OVER (PARTITION BY ITEM_GROUP_ID ORDER BY ITEM_GROUP_ID) AS ROW_NUM
    FROM {{ ref('stg_sfcc__mw_product') }}
    WHERE ID LIKE '99%' AND LENGTH(ID) = 11 AND FAMILY_ID IS NOT NULL
)

SELECT FAMILY_ID,STYLE FROM stg_sfcc_mw_style_family WHERE ROW_NUM=1