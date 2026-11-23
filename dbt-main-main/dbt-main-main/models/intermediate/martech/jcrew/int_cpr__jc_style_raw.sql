{{
  config(
    materialized = 'table',
    )
}}

WITH
stg_style_product_jc_raw AS (
    SELECT
        STYLE,
        WEB_ACTIVE_FLAG
    FROM {{ ref('stg_cpr__jc_product') }}
),

stg_style_attributes_jc_raw AS (
    SELECT
        STYLE,
        DELETE_FLAG
    FROM {{ ref('int_cpr__jc_style_attributes') }}
),

stg_cnctx_prod_info_jc_raw AS (
    SELECT
        STYLE,
        CASE
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = '' THEN 'Regular'
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = NULL THEN 'Regular'
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = 'short' THEN 'Petite'
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = 'extended calf' THEN 'Extended Calf'
            ELSE TRIM(EXTENDED_SIZE)
        END AS LABEL,
        RELATED_STYLES
    FROM {{ ref('stg_cpr__jc_style_variations') }}
),

cnctx_prod_info_jc AS (
    SELECT
        cnctx.STYLE,
        LABEL AS RAW_LABEL,
        CASE
            WHEN CONTAINS(LOWER(LABEL),'petite') THEN 'petite'
            WHEN CONTAINS(LOWER(LABEL),'plus') THEN 'plus'
            WHEN CONTAINS(LOWER(LABEL),'big') THEN 'big'
            WHEN CONTAINS(LOWER(LABEL),'tall') THEN 'tall'
            ELSE LOWER(LABEL)
        END LABEL,
        CASE
            WHEN NVL(LABEL,'')='Regular' THEN RELATED_STYLES
            ELSE ''
        END BASE2EXT,
        CASE
            WHEN NVL(LABEL,'')!='Regular' AND LENGTH(TRIM(NVL(RELATED_STYLES,'')))=5 THEN RELATED_STYLES
            ELSE ''
        END EXT2BASE
    FROM stg_cnctx_prod_info_jc_raw cnctx
        LEFT JOIN stg_style_product_jc_raw jc on cnctx.STYLE=jc.STYLE
        LEFT JOIN stg_style_attributes_jc_raw attrib on cnctx.STYLE=attrib.STYLE
    WHERE LENGTH(TRIM(NVL(cnctx.STYLE,'')))=5
        AND NVL(RELATED_STYLES,'')!=''
        AND NVL(jc.WEB_ACTIVE_FLAG,'')='1'
        AND NVL(attrib.DELETE_FLAG,'')!='' 
        AND attrib.DELETE_FLAG='N'
)

SELECT * FROM cnctx_prod_info_jc