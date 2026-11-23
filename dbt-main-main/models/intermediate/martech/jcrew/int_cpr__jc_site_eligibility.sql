{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
int_site_eligibility_raw AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_site_eligibility_raw') }}
),

stg_style_online1_jc_raw AS (
    SELECT
        STYLE,
        ONLINE_FLAG,
        DELETE_FLAG
    FROM {{ ref('int_cpr__jc_style_attributes') }}
    WHERE NVL(ONLINE_FLAG,'')='true'
),

stg_style_online2_jc_raw AS (
    SELECT
        STYLE,
        ONLINE_FLAG
    FROM {{ ref('int_cpr__jc_style_attributes') }}
    WHERE NVL(ONLINE_FLAG,'')='true'
),

int_sku_jc_raw AS (
    SELECT
        STYLE,
        SKU,
        COLOR_CD,
        COLOR_NAME,
        SIZE_CD,
        SIZE_DESC,
        VARIANT,
        STYLE||'_'||COLOR_CD AS STYLE_COLOR,
        BRAND
    FROM {{ ref('int_cpr__jc_sku') }}
),

stg_sku_inv_jc_raw AS (
    SELECT
        SKU,
        OH,
        OO,
        IS_BACKORDERED
    FROM {{ ref('int_cpr__mif__jc_sku_inv') }}
),

jc_eligible_product AS (
    SELECT
        site.STYLE,
        site.SKU,
        site.JC,
        site.FA,
        site.JCPRV,
        site.FAPRV,
        site.SALE,
        jc.BRAND as BRAND,
        CASE
            WHEN NVL(site.JC,'')='1' OR (NVL(site.SALE,'')='1' AND NVL(jc.BRAND,'')='JC') THEN 'N'
            WHEN NVL(site.JCPRV,'')='1'  THEN 'Y'
            ELSE 'N'
        END JC_UPCOMING_SKU,
        CASE
            WHEN NVL(site.FA,'')='1' OR (NVL(site.SALE,'')='2' AND NVL(jc.BRAND,'')='FA') THEN 'N'
            WHEN NVL(site.FAPRV,'')='1'  THEN 'Y'
            ELSE 'N'
        END FA_UPCOMING_SKU,
        CASE
            WHEN site.STYLE_STATUS='Y' AND attrib1.DELETE_FLAG!='Y' THEN 'A'
            ELSE 'I'
        END STYLE_STATUS,
        CASE
            WHEN SKU_STATUS='Y' THEN 'A'
            ELSE 'I'
        END SKU_STATUS,
        inv.IS_BACKORDERED
    FROM 
        int_site_eligibility_raw site
        LEFT JOIN stg_style_online1_jc_raw attrib1 ON site.STYLE=attrib1.STYLE
        LEFT JOIN stg_style_online2_jc_raw attrib2 ON site.SKU=attrib2.STYLE
        LEFT JOIN int_sku_jc_raw jc ON site.SKU=jc.SKU
        LEFT JOIN stg_sku_inv_jc_raw inv ON site.SKU=inv.SKU
    WHERE NVL(attrib1.ONLINE_FLAG,'')='true'
        AND NVL(attrib2.ONLINE_FLAG,'')='true'
        AND NVL(inv.sku,'')!=''
        AND NVL(jc.SKU,'')!=''
)

SELECT * FROM jc_eligible_product