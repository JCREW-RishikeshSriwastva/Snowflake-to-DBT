{{
    config(
        materialized='table',
        unique_key='STYLE_COLOR'
    )
}}

WITH int_jc_style_color_image AS (
    SELECT
        STYLE_COLOR,
        CASE
            WHEN NVL(ONFIGM,'')!='' THEN
                CASE 
                    WHEN NVL(EIEC,'')!='' AND NVL(ONFIGS,'')='' THEN ONFIGM||'<>'||EIEC
                    WHEN NVL(EIEC,'')!='' AND NVL(ONFIGS,'')!='' THEN ONFIGM||'<>'||ONFIGS||','||EIEC
                    ELSE ONFIGM||'<>'||ONFIGS
                END
            WHEN NVL(EIEC,'')!='' THEN EIEC||'<>'||ONFIGS
            WHEN NVL(ONFIGS,'')!='' THEN SPLIT(ONFIGS,',')[0]||'<>'||ONFIGS
        END AS HASH_STYLE_COLOR               
    FROM {{ ref('int_cpr__akamai__jc_style_color') }}
),

int_image_link AS (
    SELECT 
        STYLE_COLOR,
        CASE
            WHEN NVL(SPLIT(NVL(image.HASH_STYLE_COLOR,''),'<>')[0],'')!='' THEN 'https://{domain}.jcrew.com/s7-img-facade/'||SPLIT(image.HASH_STYLE_COLOR,'<>')[0]||'?\$crop1254\$'
        END AS IMAGE_LINK
    FROM int_jc_style_color_image image
),

int_image_ext_link AS (
    SELECT image.STYLE_COLOR, 
       CASE 
           WHEN NVL(SPLIT(NVL(image.HASH_STYLE_COLOR,''),'<>')[1],'')='' THEN ''
           ELSE ARRAY_TO_STRING(
               ARRAY_AGG('https://{domain}.jcrew.com/s7-img-facade/' || TRIM(value) || '?\$crop1254\$'), ','
           )
       END AS IMAGE_EXT
    FROM int_jc_style_color_image image, 
        LATERAL FLATTEN(INPUT => SPLIT(NVL(SPLIT(NVL(image.HASH_STYLE_COLOR,''),'<>')[1],''), ',')) 
    GROUP BY image.STYLE_COLOR, image.HASH_STYLE_COLOR
),

int_jc_image_link AS (
    SELECT
        CASE
            WHEN NVL(A.STYLE_COLOR,'')!='' THEN A.STYLE_COLOR
            ELSE B.STYLE_COLOR
        END AS STYLE_COLOR,
        A.IMAGE_LINK,
        B.IMAGE_EXT
    FROM int_image_link A
    FULL JOIN int_image_ext_link B ON A.STYLE_COLOR=B.STYLE_COLOR
)

SELECT * FROM int_jc_image_link