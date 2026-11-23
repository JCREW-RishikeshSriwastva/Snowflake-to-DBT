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

int_cpr_jc_sku AS (
    SELECT
        SKU,
        STYLE,
        WEB_ACTIVE_FLAG,
        DELETE_FLAG,
        US_LIST_PRICE,
        US_SALE_PRICE,
        OH,
        OO,
        SHORT_DESCRIPTION
    FROM {{ ref('int_cpr__jc_sku') }}
),
 
stg_site_eligibility AS (
    SELECT
        product.STYLE,
        site.SKU,
		jc.DELETE_FLAG,
        product.STYLE_STATUS,		
        site.JC,
        site.FA,
        site.JCPRV,
        site.FAPRV,
        site.SALE,
        site.LOAD_DT,
        jc.US_LIST_PRICE,
        jc.US_SALE_PRICE,
        jc.OH,
        jc.OO,
        jc.SHORT_DESCRIPTION
    FROM site_eligibility_raw site 
    LEFT OUTER JOIN int_cpr_jc_sku jc ON site.SKU=jc.SKU
    LEFT OUTER JOIN stg_style_product_raw product ON jc.STYLE=product.STYLE
)
 
SELECT * FROM stg_site_eligibility 
WHERE (DELETE_FLAG='N' AND STYLE_STATUS='Y') AND (FA='1' OR (sale='1' OR sale='2'))


