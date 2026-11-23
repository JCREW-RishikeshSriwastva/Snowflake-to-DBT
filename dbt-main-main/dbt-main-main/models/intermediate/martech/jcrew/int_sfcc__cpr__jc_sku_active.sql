{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
int_sfcc_active_category_export AS (
    SELECT
        STYLE,
        LISTAGG(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CATEGORY_ID,'|','~'),'categories',''),'-',' '),'~~','~'),'"','""'),'|') WITHIN GROUP (ORDER BY CATEGORY_ID) AS CATEGORY_ID
    FROM {{ ref('int_cpr__jc_canonical_cat_style') }}
    GROUP BY STYLE    
),

int_sfcc_active_category_export_canonical AS (
    SELECT * FROM (
        SELECT
            STYLE,
            REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(COMBINED_CANONICAL_CATEGORY_ID,'|','~'),'categories',''),'-',' '),'~~','~'),'"','""') AS CANONICAL_CAT_ID,
            ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY STYLE) AS ROW_NUM
        FROM {{ ref('int_cpr__jc_canonical_cat_style') }}  
    ) WHERE ROW_NUM=1
),

int_jc_site_eligibility_raw AS (
    SELECT A.*,B.DELETE_FLAG FROM 
    {{ ref('int_cpr__jc_site_eligibility_raw') }} A
    LEFT JOIN
    {{ ref('int_cpr__jc_style_attributes') }} B
    ON A.STYLE=B.STYLE
),

int_sfcc_sku_active AS (
    SELECT 
        B.*,
        A.CATEGORY_ID,
        C.CANONICAL_CAT_ID,
        CASE 
            WHEN JC IS NULL AND JCPRV IS NULL AND SALE='1' THEN TRUE
            ELSE FALSE
        END AS SALE_ONLY
    FROM int_sfcc_active_category_export A 
    INNER JOIN 
    (SELECT *
    FROM int_jc_site_eligibility_raw
    WHERE STYLE_STATUS='Y' AND DELETE_FLAG='N' AND (JC='1' OR (SALE='1' OR SALE='2'))) B
    ON A.STYLE=B.STYLE
    LEFT JOIN int_sfcc_active_category_export_canonical C on A.STYLE=C.STYLE
)

SELECT * FROM int_sfcc_sku_active