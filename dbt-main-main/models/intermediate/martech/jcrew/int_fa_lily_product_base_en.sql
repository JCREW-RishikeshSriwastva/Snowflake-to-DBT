{{
    config(
        materialized='table',
        unique_key='STYLE_COLOR_CODE'
    )
}}

WITH
sfcc_active_sku AS (
    SELECT SKU
    FROM {{ ref('int_sfcc__cpr__fa_sku_active') }}
    WHERE SALE_ONLY!=TRUE
    UNION
    SELECT SKU
    FROM {{ ref('int_sfcc__cpr__fa_sku_active_upcoming') }}
),

int_categories_id AS (
    SELECT 
        CASE
            WHEN B.STYLE IS NOT NULL THEN B.STYLE
            ELSE A.STYLE
        END AS STYLE,
        CASE
            WHEN NVL(B.CATEGORY_ID,'')!='' AND NVL(A.CATEGORY_ID,'')!='' THEN B.CATEGORY_ID || '|' || A.CATEGORY_ID
            WHEN NVL(B.CATEGORY_ID,'')!='' AND NVL(A.CATEGORY_ID,'')='' THEN B.CATEGORY_ID
            WHEN NVL(B.CATEGORY_ID,'')='' AND NVL(A.CATEGORY_ID,'')!='' THEN A.CATEGORY_ID
            ELSE ''
        END AS CATEGORY_ID,
        CASE
            WHEN B.STYLE IS NOT NULL THEN ''
            ELSE 
                CASE
                    WHEN NVL(SPLIT(SPLIT(A.CANONICAL_CAT_ID,'|')[0],'~')[4],'')='' THEN SPLIT(A.CANONICAL_CAT_ID,'|')[0]
                    ELSE SPLIT(SPLIT(A.CANONICAL_CAT_ID,'|')[0],'~')[0] ||'~'|| SPLIT(SPLIT(A.CANONICAL_CAT_ID,'|')[0],'~')[1] ||'~'|| 
                                SPLIT(SPLIT(A.CANONICAL_CAT_ID,'|')[0],'~')[2] ||'~'|| SPLIT(SPLIT(A.CANONICAL_CAT_ID,'|')[0],'~')[3]
                END
        END AS CANONICAL_CAT_ID
    FROM
    (SELECT 
        STYLE,
        LISTAGG(CATEGORY_ID,'|') AS CATEGORY_ID,
        LISTAGG(CANONICAL_CAT_ID,'|') AS CANONICAL_CAT_ID
    FROM (SELECT DISTINCT STYLE, CATEGORY_ID, CANONICAL_CAT_ID FROM {{ ref('int_sfcc__cpr__fa_sku_active') }})
    GROUP BY STYLE) A
    FULL JOIN 
    (SELECT  
        STYLE,
        LISTAGG(CATEGORY_ID,'|') AS CATEGORY_ID,
        '' AS CANONICAL_CAT_ID
    FROM (SELECT DISTINCT STYLE, CATEGORY_ID FROM {{ ref('int_sfcc__cpr__fa_sku_active_upcoming') }})
    GROUP BY STYLE) B
    ON A.STYLE=B.STYLE
),

int_jc_sku AS (
  SELECT
    SKU,
    STYLE,
    DIV_NAME,
    LINE_NAME,
    DEPT_NAME,
    CLASS_NAME,
    CAT_NAME,
    LABEL,
    BASE_STYLE,
    COLOR_CD,
    STYLE || '_' || COLOR_CD AS STYLE_COLOR,
    TRIM(REPLACE(COLOR_NAME,COLOR_CD,'')) AS COLOR_NAME,
    SHORT_DESCRIPTION AS TITLE,
    ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(LONG_DESCRIPTION,LONG_DESCRIPTION_FIT,LONG_DESCRIPTION_TECH),' ') AS DESCRIPTION,
    CASE
        WHEN AGE='infant' THEN 'Babys'
        WHEN AGE='kids' AND GENDER='male' THEN 'Boys'
        WHEN AGE='kids' AND GENDER='female' THEN 'Girls'
        WHEN AGE='adult' AND GENDER='male' THEN 'Men'
        WHEN AGE='adult' AND GENDER='female' THEN 'Women'
    END AS GENDER,
    --ROW_NUMBER() OVER (PARTITION BY STYLE_COLOR ORDER BY STYLE_COLOR desc) AS ROW_NUM
  FROM {{ ref('int_cpr__jc_sku') }}
),

int_akamai_images AS (
    SELECT
        STYLE_COLOR,
        CASE
            WHEN NVL(EIEC,'')!='' THEN REPLACE('https://www.jcrew.com/s7-img-facade/{$eiec}?\$pdp_fs418_3x_zoom\$','{$eiec}',EIEC)
            ELSE NULL
        END AS EIEC,
        CASE
            WHEN NVL(SWATCH,'')!='' THEN REPLACE('https://www.jcrew.com/s7-img-facade/{$swatch}?\$pdp_fs418_3x_zoom\$','{$swatch}',SWATCH)
            ELSE NULL
        END AS SWATCH,
        CASE
            WHEN NVL(ONFIGM,'')!='' THEN REPLACE('https://www.jcrew.com/s7-img-facade/{$onfigm}?\$pdp_fs418_3x_zoom\$','{$onfigm}',ONFIGM)
            ELSE NULL
        END AS ONFIGM
    FROM {{ ref('int_cpr__akamai__jc_style_color') }}
),

int_akamai_images_onfigs AS (
    SELECT
        STYLE_COLOR,
        LISTAGG(
            REPLACE('https://www.jcrew.com/s7-img-facade/{$onfigs}?$pdp_fs418_3x_zoom$', '{$onfigs}', value),
            '|'
        ) AS ONFIGS
    FROM {{ ref('int_cpr__akamai__jc_style_color') }},
        LATERAL SPLIT_TO_TABLE(ONFIGS, ',')
    WHERE TRIM(value) IS NOT NULL AND TRIM(value) <> ''
    GROUP BY STYLE_COLOR
),

jc_lily_product_base_en AS (
    SELECT 
        'jcrew_grp' AS BRAND,
        B.STYLE_COLOR AS STYLE_COLOR_CODE,
        B.STYLE AS PARENT_ID,
        TITLE,
        DESCRIPTION,
        GENDER,
        NVL(E.CATEGORY_ID,'') AS PRODUCT_TYPE,
        NVL(E.CANONICAL_CAT_ID,'') AS INTERNAL_PRODUCT_TYPE,
        CLASS_NAME,
        CAT_NAME,
        COLOR_CD AS COLOR_ID,
        COLOR_NAME,
        ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(EIEC,SWATCH,ONFIGM,ONFIGS),'|') AS URLS,
        ROW_NUMBER() OVER (PARTITION BY B.STYLE_COLOR ORDER BY B.STYLE_COLOR) AS ROW_NUM
    FROM sfcc_active_sku A
    LEFT JOIN int_jc_sku B on A.SKU=B.SKU
    LEFT JOIN int_akamai_images C on B.STYLE_COLOR=C.STYLE_COLOR
    LEFT JOIN int_akamai_images_onfigs D on B.STYLE_COLOR=D.STYLE_COLOR
    LEFT JOIN int_categories_id E on B.BASE_STYLE =  E.STYLE
    --WHERE B.ROW_NUM = 1
)

SELECT * FROM jc_lily_product_base_en WHERE ROW_NUM=1