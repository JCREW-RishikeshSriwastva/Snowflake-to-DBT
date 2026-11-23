{{
    config(
        materialized='table'
    )
}}

WITH stg_akamai_images AS (
    SELECT
        SPLIT(NAME,'_')[0] AS STYLE,
        SPLIT(NAME,'_')[1] AS COLOR,
        SPLIT(NAME,'_')[0] || '_' || SPLIT(NAME,'_')[1] AS STYLE_COLOR,
        SPLIT(NAME,'_')[2] AS SHOT,
        SPLIT(NAME,'_')[3] AS MODEL
    FROM {{ ref('stg_akamai__jc_images') }}
    WHERE REGEXP_LIKE(NAME, '^[A-Z0-9]{5}_[A-Z0-9]{6}(_[a-z][a-z0-9]{0,2}){0,3}$')
    AND NAME NOT RLIKE '_b$'
    AND NAME NOT RLIKE '_is$'
    AND NAME NOT RLIKE '_s$'
),

stg_akamai_videos AS (
    SELECT
        NAME
    FROM {{ ref('stg_akamai__jc_videos') }}
),

stg_jc_sku_raw AS (
    SELECT STYLE || '_' || COLOR_CD AS SKU_STYLE_COLOR
    FROM {{ ref('stg_cpr__jc_sku') }}
),

int_jc_style AS (
    SELECT
        EXT,
        BASE
    FROM {{ ref('int_cpr__jc_style') }}
),

stg_style_attributes_jc AS (
    SELECT
        STYLE,
        DEFAULT_COLOR_CODE
    FROM {{ ref('stg_cpr__jc_style_attributes') }}
    WHERE LENGTH(STYLE)=5
),

jc_style_color_images_temp AS (
    SELECT
        img.STYLE,
        img.COLOR,
        STYLE_COLOR,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'')='' THEN img.STYLE_COLOR END, ',') AS EIEC,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'')='m' THEN img.STYLE_COLOR || '_m' END, ',') AS ONFIGM,
        LISTAGG(CASE WHEN NVL(MODEL,'')='' AND NVL(SHOT,'')='sw' THEN img.STYLE_COLOR || '_sw' END, ',') AS SWATCH,
        LISTAGG(CASE 
                    WHEN NVL(MODEL,'')='' 
                    AND NVL(SHOT,'') NOT IN ('','m','sw') 
                    AND NVL(SHOT,'') IN ('d1','d2','d3','d4','d5','d6','d7','d8','d9','d10','d11','d12','d13','d14','d15','d16','d17','d18','d19','g1','v','ed') 
                    THEN STYLE_COLOR|| '_' || SHOT END, ',') AS ONFIGS
    FROM stg_akamai_images img
    LEFT JOIN int_jc_style sty ON img.STYLE=sty.EXT
    WHERE NVL(sty.BASE,'')=''
    GROUP BY img.STYLE_COLOR,img.style,img.COLOR
),

jc_style_color_images_temp2 AS (
    SELECT
        temp.STYLE,
        temp.COLOR,
        STYLE_COLOR,
        'N' AS IS_EXT,
        CASE
            WHEN NVL(temp.COLOR,'') = NVL(attrib.DEFAULT_COLOR_CODE,'') AND  NVL(temp.COLOR,'')!='' THEN 'Y'
            ELSE 'N'
        END AS IS_DEFAULT,
        attrib.DEFAULT_COLOR_CODE,
        STYLE_COLOR AS BASE_COLOR,
        EIEC,
        SWATCH,
        ONFIGM,
        CASE
            WHEN NVL(ONFIGS,'')!='' AND NVL(temp.COLOR,'')=NVL(attrib.DEFAULT_COLOR_CODE,'') AND ONFIGS LIKE '%_v%' AND NVL(vid.NAME,'')='' THEN LEFT(ONFIGS, LENGTH(ONFIGS) - 15)
            WHEN NVL(ONFIGS,'')!='' AND NVL(temp.COLOR,'')!=NVL(attrib.DEFAULT_COLOR_CODE,'') AND ONFIGS NOT LIKE '%_v%' AND NVL(vid2.NAME,'')!='' THEN ONFIGS ||','|| STYLE_COLOR || '_v'
            ELSE ONFIGS
        END AS ONFIGS
    FROM jc_style_color_images_temp temp
    LEFT JOIN stg_style_attributes_jc attrib ON temp.STYLE=attrib.STYLE
    LEFT JOIN stg_akamai_videos vid on temp.STYLE_COLOR||'_v.mp4'=vid.NAME
    LEFT JOIN stg_akamai_videos vid2 on temp.STYLE_COLOR||'_v_sm.mp4'=vid2.NAME
),

jc_base_style_color_images AS (
    SELECT
        EXT||'_'||SPLIT(STYLE_COLOR,'_')[1] AS STYLE_COLOR,
        'Y' AS IS_EXT,
        CASE
            WHEN NVL(COLOR,'')=NVL(DEFAULT_COLOR_CODE,'') AND NVL(COLOR,'')!='' THEN 'Y'
            ELSE 'N'
        END AS IS_DEFAULT,
        BASE_COLOR,
        EIEC,
        SWATCH,
        ONFIGM,
        ONFIGS
    FROM jc_style_color_images_temp2 temp
    INNER JOIN int_jc_style sty ON temp.STYLE=sty.BASE
),

jc_style_color_images AS (
    SELECT STYLE_COLOR,IS_EXT,IS_DEFAULT,BASE_COLOR,EIEC,SWATCH,ONFIGM,ONFIGS
    FROM jc_style_color_images_temp2
    UNION
    SELECT STYLE_COLOR,IS_EXT,IS_DEFAULT,BASE_COLOR,EIEC,SWATCH,ONFIGM,ONFIGS
    FROM jc_base_style_color_images
)

select * from jc_style_color_images


