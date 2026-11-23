{{
    config(
        materialized='table',
        unique_key='ga_productSku'
    )
}}

WITH 
int_mw_style AS (
    SELECT
        EXT AS STYLE,
        BASE AS BASE_STYLE
    FROM {{ ref('int_mif__mw_style') }}
),

int_mw_COST AS (
    SELECT
        STYLE,
        MIN(COST) AS COST
    FROM {{ ref('int_mif__mw_us_price') }}
    GROUP BY STYLE
),

int_mif__mw_style_attributes AS (
    SELECT
        STYLE,
        SHORT_DESCRIPTION
    FROM {{ ref('int_mif__mw_style_description') }}
    WHERE LENGTH(STYLE)=5
),

stg_mif_mw_ext_attrib AS (
    SELECT
        STYLE,
        CASE
            WHEN NVL(UPPER(THIRDDPARTYBRAND),'')='MADEWELL' THEN 'Madewell'
            ELSE THIRDDPARTYBRAND
        END AS THIRDDPARTYBRAND
    FROM {{ ref('int_mif__mw_product_ext_attrib') }}
),

int_mw_product_hierarchy AS (
    SELECT
        STYLE,
        CASE
            WHEN AGE='infant' THEN 'Babys'
            WHEN AGE='kids' AND GENDER='male' THEN 'Boys'
            WHEN AGE='kids' AND GENDER='female' THEN 'Girls'
            WHEN AGE='adult' AND GENDER='male' THEN 'Men'
            WHEN AGE='adult' AND GENDER='female' THEN 'Women'
        END AS GENDER,
        DESCRIPTION,
        DIV_NAME ||' ('|| DIV_CD_M ||')' AS DIV,
        LINE_NAME ||' ('|| LINE_CD_M ||')' AS LINE,
        DEPT_NAME ||' ('|| DEPT_CD_M ||')' AS DEPT,
        CLASS_NAME ||' ('|| CLASS_CD_M ||')' AS CLASS,
        CAT_NAME ||' ('|| CAT_CD_M ||')' AS CAT,
        CASE
            WHEN BRAND='JC' THEN 'J.Crew'
            WHEN BRAND='FA' THEN 'J.Crew Factory'
            WHEN BRAND='MW' THEN 'Madewell'
        END AS BRAND
    FROM {{ ref('int_cpr__jc_product_hierarchy') }}
    WHERE BRAND='MW'
),

mw_sku_mirakl AS (
    SELECT
        STYLE,
        IS_MARKETPLACE
    FROM {{ ref('int_mif__mw_style_marketplace') }}
),

ga_sap_hierarchy AS (
    SELECT
        ph.STYLE AS ga_productSku,
        GENDER AS ga_dimension71,
        DIV AS ga_dimension34,
        LINE AS ga_dimension35,
        DEPT AS ga_dimension36,
        CLASS AS ga_dimension37,
        CAT AS ga_dimension38,
        CASE
            WHEN NVL(THIRDDPARTYBRAND,'')!='' THEN THIRDDPARTYBRAND
            ELSE ph.BRAND
        END AS ga_productBrand,
        COST AS ga_dimension85,
        CASE
            WHEN NVL(jsm.IS_MARKETPLACE,'')='Y' THEN 'Marketplace'
            ELSE 'Non-Marketplace'
        END AS ga_dimension86,
        DESCRIPTION AS ga_dimension96,
        CASE 
            WHEN NVL(TRIM(jsa.SHORT_DESCRIPTION),'')!='' THEN jsa.SHORT_DESCRIPTION
            ELSE DESCRIPTION
        END AS ga_dimension97,
        CASE
            WHEN NVL(sty.STYLE,'')!='' THEN sty.STYLE
            ELSE ph.STYLE
        END AS ga_dimension98
    FROM int_mw_product_hierarchy ph
    LEFT JOIN int_mw_COST sc ON ph.STYLE=sc.STYLE
    LEFT JOIN int_mif__mw_style_attributes jsa ON ph.STYLE=jsa.STYLE
    LEFT JOIN int_mw_style sty ON ph.STYLE=sty.STYLE
    LEFT JOIN mw_sku_mirakl jsm ON ph.STYLE=jsm.STYLE
    LEFT JOIN stg_mif_mw_ext_attrib ext on ph.STYLE=ext.STYLE
)

SELECT * FROM ga_sap_hierarchy