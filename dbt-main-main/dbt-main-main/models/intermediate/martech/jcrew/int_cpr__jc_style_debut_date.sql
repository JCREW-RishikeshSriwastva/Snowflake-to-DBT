{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
jc_sku_raw AS (
    SELECT
        TRIM(NVL(STYLE,'')) AS STYLE,
        SKU,
        COLOR_CD
    FROM {{ ref('int_cpr__jc_sku') }}
),

stg_style_attributes_jc_raw AS (
    SELECT
        STYLE,
        DEBUT_DATE
    FROM {{ ref('int_cpr__jc_style_attributes') }}
),

stg_style_debut_date_raw AS (
    SELECT
        jc.STYLE as STYLE,
        CASE
            WHEN attrib.DEBUT_DATE is not null THEN TO_DATE(attrib.DEBUT_DATE)   
            --ELSE CURRENT_DATE()
        END DEBUT_DATE
    FROM
        jc_sku_raw jc
        LEFT JOIN stg_style_attributes_jc_raw attrib ON jc.SKU=attrib.STYLE
    WHERE
        jc.STYLE!=''
),

stg_style_color_debut_date_raw AS (
    SELECT
        jc.STYLE||'_'||jc.COLOR_CD AS STYLE,
        CASE
            WHEN attrib.DEBUT_DATE is not null THEN TO_DATE(attrib.DEBUT_DATE)   
            --ELSE CURRENT_DATE()
        END DEBUT_DATE
    FROM
        jc_sku_raw jc
        LEFT JOIN stg_style_attributes_jc_raw attrib ON jc.SKU=attrib.STYLE
    WHERE
        jc.STYLE!=''
),

stg_distinct_style_debut_date_raw AS (
    SELECT
        STYLE,
        MIN(DEBUT_DATE) AS DEBUT_DATE
    FROM
        stg_style_debut_date_raw
    WHERE DEBUT_DATE IS NOT NULL
    GROUP BY STYLE
),

stg_distinct_style_color_debut_date_raw AS (
    SELECT
        STYLE,
        MIN(DEBUT_DATE) AS DEBUT_DATE
    FROM
        stg_style_color_debut_date_raw
    WHERE DEBUT_DATE IS NOT NULL
    GROUP BY STYLE
),

stg_style_debut_date AS (
    SELECT *
    FROM stg_distinct_style_debut_date_raw
    UNION
    SELECT *
    FROM stg_distinct_style_color_debut_date_raw
)

SELECT * FROM stg_style_debut_date