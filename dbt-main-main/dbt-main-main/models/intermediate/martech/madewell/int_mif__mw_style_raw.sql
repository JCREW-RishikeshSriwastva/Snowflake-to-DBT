{{
  config(
    materialized = 'table',
    )
}}

WITH
stg_cnctx_prod_info_mw_raw AS (
    SELECT
        STYLE,
        CASE
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = '' THEN 'Standard'
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = NULL THEN 'Standard'
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = 'short' THEN 'Petite'
            WHEN LOWER(TRIM(EXTENDED_SIZE)) = 'extended calf' THEN 'Extended Calf'
            ELSE TRIM(EXTENDED_SIZE)
        END AS LABEL,
        RELATED_STYLES
    FROM {{ ref('stg_mif__mw_style_variations') }}
),

cnctx_prod_info_mw AS (
    SELECT
        cnctx.STYLE,
        LABEL,
        CASE
            WHEN NVL(LABEL,'')='Standard' THEN RELATED_STYLES
            ELSE ''
        END BASE2EXT,
        CASE
            WHEN NVL(LABEL,'')!='Standard' AND LENGTH(TRIM(NVL(RELATED_STYLES,'')))=5 THEN RELATED_STYLES
            ELSE ''
        END EXT2BASE
    FROM stg_cnctx_prod_info_mw_raw cnctx
    WHERE LENGTH(TRIM(NVL(cnctx.STYLE,'')))=5
        AND NVL(RELATED_STYLES,'')!=''
)

SELECT * FROM cnctx_prod_info_mw