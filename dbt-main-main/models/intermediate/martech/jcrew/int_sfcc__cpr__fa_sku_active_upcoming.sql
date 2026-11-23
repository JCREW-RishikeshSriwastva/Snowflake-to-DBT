{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
int_sfcc_upcoming_category_export AS (
    SELECT
        STYLE,
        LISTAGG(REPLACE(REPLACE(REPLACE(REPLACE(CATEGORY_ID,'|','~'),'categories',''),'-',' '),'~~','~'),'|') WITHIN GROUP (ORDER BY CATEGORY_ID) AS CATEGORY_ID
    FROM {{ ref('int_sfcc__fa_upcoming_category_export') }}
    GROUP BY STYLE
),

int_jc_site_eligibility_raw AS (
    SELECT A.*,B.DELETE_FLAG FROM 
    {{ ref('int_cpr__jc_site_eligibility_raw') }} A
    LEFT JOIN
    {{ ref('int_cpr__jc_style_attributes') }} B
    ON A.STYLE=B.STYLE
),

int_sfcc_sku_upcoming AS (
    SELECT 
        B.*,
        A.CATEGORY_ID,
        NULL AS SALE_ONLY
    FROM int_sfcc_upcoming_category_export A 
    INNER JOIN 
    (SELECT *
    FROM int_jc_site_eligibility_raw
    WHERE STYLE_STATUS='Y' AND DELETE_FLAG='N' AND FAPRV='1') B
    ON A.STYLE=B.STYLE
)

SELECT * FROM int_sfcc_sku_upcoming