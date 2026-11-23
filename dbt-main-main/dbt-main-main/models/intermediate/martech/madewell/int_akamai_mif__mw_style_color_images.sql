{{
    config(
        materialized='table'
    )
}}

WITH
mw_product_hierarchy AS (
    SELECT
        STYLE,
        DIV_CD_M,
        LINE_CD_M,
        DEPT_CD_M,
        CLASS_CD_M,
        CAT_CD_M,
        DESCRIPTION
    FROM {{ ref('int_mif__mw_product_hierarchy') }}
),

mw_shots_code AS (
    SELECT *
    FROM {{ ref('ref_mkt_mw_shots_code') }}
),

mw_style_ext AS (
    SELECT
        EXT AS STYLE,
        LABEL,
        BASE
    FROM {{ ref('int_mif__mw_style') }}
    WHERE LABEL<>'Plus'
),

mw_akamai_images AS (
    SELECT
        SPLIT(name,'_')[0] AS STYLE,
        SPLIT(name,'_')[0] || '_' || SPLIT(name,'_')[1] AS STYLE_COLOR,
        SPLIT(name,'_')[2] AS SHOT,
        SPLIT(name,'_')[3] AS MODEL
    FROM {{ ref('stg_akamai__mw_shots') }}
    WHERE REGEXP_LIKE(name, '^[A-Z0-9]{5}_[A-Z0-9]{6}(_[a-z][a-z0-9]{0,2}){0,3}$')
    AND NOT name LIKE '%_is'
    AND NOT name LIKE '%_s'
),

mw_style_color_images_temp1 AS (
    SELECT
        img.STYLE,
        img.STYLE_COLOR,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'')='' THEN img.STYLE_COLOR END, ',') AS EIEC,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'')='m' THEN img.STYLE_COLOR || '_m' END, ',') AS ONFIGM,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'')='sw' THEN img.STYLE_COLOR || '_sw' END, ',') AS SWATCH,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'') NOT IN ('','m','sw') THEN '_' || SHOT END, ',') AS ONFIGS
    FROM mw_akamai_images img
    LEFT JOIN mw_style_ext ext ON img.STYLE=ext.STYLE
   WHERE --NVL(img.SHOT,'')<>'d6'
    --AND 
    NVL(ext.BASE,'')=''
    GROUP BY img.STYLE_COLOR,img.style
),

mw_style_color_images_temp2 AS (
    SELECT
        temp1.STYLE AS STYLE,
        STYLE_COLOR,
        'N' AS IS_EXT,
        'N' AS IS_DEFAULT,
        STYLE_COLOR AS BASE_COLOR,
        EIEC,
        SWATCH,
        ONFIGM AS ONFIG,
        CASE
            WHEN NVL(ONFIGS,'')!='' THEN
                CASE
                    WHEN NVL(cat.TYPE,'')!='' THEN ARRAY_TO_STRING(ARRAY_INTERSECTION(SPLIT(cat.SHOTS,','),SPLIT(ONFIGS, ',')),',')
                    WHEN NVL(class.TYPE,'')!='' THEN ARRAY_TO_STRING(ARRAY_INTERSECTION(SPLIT(class.SHOTS,','),SPLIT(ONFIGS, ',')),',')
                    WHEN NVL(dept.TYPE,'')!='' THEN ARRAY_TO_STRING(ARRAY_INTERSECTION(SPLIT(dept.SHOTS,','),SPLIT(ONFIGS, ',')),',')
                    WHEN NVL(line.TYPE,'')!='' THEN ARRAY_TO_STRING(ARRAY_INTERSECTION(SPLIT(line.SHOTS,','),SPLIT(ONFIGS, ',')),',')
                    WHEN NVL(div.TYPE,'')!='' THEN ARRAY_TO_STRING(ARRAY_INTERSECTION(SPLIT(div.SHOTS,','),SPLIT(ONFIGS, ',')),',')
                    ELSE ARRAY_TO_STRING(ARRAY_INTERSECTION(SPLIT('_m,_d1,_d2,_d3,_d4,_d5,_d8,_d9,_d10,_d6,_d7,_ld',','),SPLIT(ONFIGS, ',')),',')
                END
        END AS SHOTS
    FROM mw_style_color_images_temp1 temp1
    LEFT JOIN mw_product_hierarchy hierarchy ON temp1.STYLE=hierarchy.STYLE
    LEFT JOIN mw_shots_code cat on hierarchy.CAT_CD_M=cat.TYPE
    LEFT JOIN mw_shots_code class on hierarchy.CLASS_CD_M=class.TYPE
    LEFT JOIN mw_shots_code dept on hierarchy.DEPT_CD_M=dept.TYPE
    LEFT JOIN mw_shots_code line on hierarchy.LINE_CD_M=line.TYPE
    LEFT JOIN mw_shots_code div on hierarchy.DIV_CD_M=div.TYPE
),

mw_style_color_images_base AS (
    SELECT
        ext.STYLE AS STYLE,
        ext.STYLE || '_' || SPLIT(STYLE_COLOR,'_')[1] AS STYLE_COLOR,
        'Y' AS IS_EXT,
        'N' AS IS_DEFAULT,
        BASE_COLOR,
        EIEC,
        SWATCH,
        ONFIG,
        SHOTS
    FROM mw_style_color_images_temp2 temp2
    LEFT JOIN mw_style_ext ext ON temp2.STYLE=ext.BASE
    WHERE NVL(ext.BASE,'')!=''
),

mw_style_color_images AS (
    SELECT STYLE_COLOR,IS_EXT,IS_DEFAULT,BASE_COLOR,EIEC,SWATCH,ONFIG,SHOTS
    FROM mw_style_color_images_temp2
    UNION
    SELECT STYLE_COLOR,IS_EXT,IS_DEFAULT,BASE_COLOR,EIEC,SWATCH,ONFIG,SHOTS
    FROM mw_style_color_images_base
)

SELECT * FROM mw_style_color_images