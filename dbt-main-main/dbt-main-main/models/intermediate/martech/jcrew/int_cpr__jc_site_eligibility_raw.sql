{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH
stg_style_product_raw AS (
    SELECT
        STYLE,
        CASE
            WHEN NVL(WEB_ACTIVE_FLAG,'')='1' THEN 'Y'
            ELSE 'N'
        END STYLE_STATUS       
    FROM {{ ref('stg_cpr__jc_product') }}
),

stg_sku_jc_raw AS (
    SELECT
        SKU,
        STYLE,
        CASE
            WHEN NVL(WEB_ACTIVE_FLAG,'')='1' THEN 'Y'
            ELSE 'N'
        END SKU_STATUS
    FROM {{ ref('stg_cpr__jc_sku') }}
),

site_eligibility_raw AS (
    SELECT
        SKU,
        JC,
        FA,
        JCPRV,
        FAPRV,
        SALE,
        LOAD_DT
    FROM {{ ref('stg_cpr__jc_site_eligibility') }}
),

stg_site_eligibility AS (
    SELECT
        jc.STYLE,
        site.SKU,
        jc.SKU_STATUS,
        product.STYLE_STATUS,
        site.JC,
        site.FA,
        site.JCPRV,
        site.FAPRV,
        site.SALE,
        site.LOAD_DT
    FROM
        site_eligibility_raw site 
        LEFT JOIN stg_sku_jc_raw jc ON site.SKU=jc.SKU
        LEFT JOIN stg_style_product_raw product ON jc.STYLE=product.STYLE
)

SELECT * FROM stg_site_eligibility