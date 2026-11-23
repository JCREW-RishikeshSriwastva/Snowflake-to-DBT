{{
    config(
        materialized='table',
        unique_key='style_brand'
    )
}}

WITH 
map_brand AS (
    SELECT
        brand_id,
        brand_name
    FROM {{ ref('stg_map__mw_mapbrand') }}
),

map_style AS (
    SELECT
        style_code,
        style_id,
        occasion_id
    FROM {{ ref('stg_map__mw_mapstyle') }}
    WHERE NVL(TRIM(style_code),'')!=''
    AND NVL(TRIM(occasion_id),'')!=''
    AND LENGTH(style_code)=5
),

map_occasion AS (
    SELECT
        occasion_id,
        brand_id,
        occasion
    FROM {{ ref('stg_map__mw_cmapoccasion') }}
),

map_style_occasion AS (
    SELECT
        A.style_code AS style,
        B.brand_id,
        LISTAGG(B.occasion,',') AS style_occasion
    FROM map_style A 
    INNER JOIN map_occasion B ON A.occasion_id=B.occasion_id
    GROUP BY A.style_code,B.brand_id
)

SELECT style || '_' || brand_name AS style_brand,style,brand_name,style_occasion FROM map_style_occasion A
INNER JOIN map_brand B ON A.brand_id=B.brand_id