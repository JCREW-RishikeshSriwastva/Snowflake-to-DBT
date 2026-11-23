{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
mw_base_style AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style') }}
),

mw_long_description AS (
    SELECT
        PRD_ID,
        {{html_entity_decode('PRD_ATR_VAL')}} AS PRD_ATR_VAL
    FROM {{ ref('stg_mif__mw_product_attribute') }}
    WHERE PRD_ATTRIBUTE='mw_long_description'
),

mw_long_description1 AS (
    SELECT
        PRD_ID,
        {{html_entity_decode('PRD_ATR_VAL')}} AS PRD_ATR_VAL
    FROM {{ ref('stg_mif__mw_product_attribute') }}
    WHERE PRD_ATTRIBUTE='mw_long_description1'
),

mw_long_description2 AS (
    SELECT
        PRD_ID,
        {{html_entity_decode('PRD_ATR_VAL')}} AS PRD_ATR_VAL
    FROM {{ ref('stg_mif__mw_product_attribute') }}
    WHERE PRD_ATTRIBUTE='mw_long_description2'
),

mw_short_description AS (
    SELECT
        PRD_ID,
        {{html_entity_decode('PRD_ATR_VAL')}} AS PRD_ATR_VAL
    FROM {{ ref('stg_mif__mw_product_attribute') }}
    WHERE PRD_ATTRIBUTE='mw_product_short_desc'
),

mw_style_description_temp AS (
    SELECT
        DISTINCT skus.STYLE as STYLE,
        jpa3.prd_atr_val as SHORT_DESCRIPTION,
        CASE
        WHEN TRIM (NVL(jpa.prd_atr_val,''))!=''
            THEN REPLACE(REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE (TRIM (NVL(jpa.prd_atr_val,'')) || TRIM (NVL(jpa2.prd_atr_val,'')),'\t', ' '), '<[^>]*>', ''),'<.*?>', ''),'<', ''),'>', '')
        WHEN TRIM (NVL(jpa1.prd_atr_val,''))!=''
            THEN REPLACE(REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE (TRIM (NVL(jpa1.prd_atr_val,'')) || TRIM (NVL(jpa2.prd_atr_val,'')),'\t', ' '), '<[^>]*>', ''),'<.*?>', ''),'<', ''),'>', '')
        ELSE ''
        END LONG_DESCRIPTION
    FROM {{ ref('stg_mif__mw_sku') }} skus
        left join mw_long_description jpa on skus.STYLE=jpa.PRD_ID
        left join mw_long_description1 jpa1 on skus.STYLE=jpa1.PRD_ID
        left join mw_long_description2 jpa2 on skus.STYLE=jpa2.PRD_ID
        left join mw_short_description jpa3 on skus.STYLE=jpa3.PRD_ID
),

mw_style_base_description_temp AS (
    SELECT
        STYLE,
        REPLACE(REPLACE(SHORT_DESCRIPTION,CHAR(13),' '),CHAR(10),' ') AS SHORT_DESCRIPTION,
        REPLACE(REPLACE(LONG_DESCRIPTION,CHAR(13),' '),CHAR(10),' ') AS LONG_DESCRIPTION,
        CASE
            WHEN NVL(LABEL,'')!='' THEN LABEL
            ELSE ''
        END AS LABEL,
        CASE
            WHEN NVL(BASE,'')!='' THEN BASE
            ELSE STYLE
        END AS BASE_STYLE
    FROM mw_style_description_temp descs
    LEFT JOIN mw_base_style base ON descs.STYLE=base.EXT
),

mw_style_base_description AS (
    SELECT
        desc1.STYLE,
        desc1.SHORT_DESCRIPTION,
        desc1.LONG_DESCRIPTION,
        desc1.LABEL,
        desc1.BASE_STYLE,
        CASE
            WHEN NVL(desc2.SHORT_DESCRIPTION,'')!='' THEN desc2.SHORT_DESCRIPTION
            ELSE desc1.SHORT_DESCRIPTION
        END AS BASE_STYLE_SHORT_DESRIPTION
    FROM mw_style_base_description_temp desc1
    LEFT JOIN mw_style_description_temp desc2
    ON desc1.BASE_STYLE=desc2.STYLE
)

SELECT * FROM mw_style_base_description