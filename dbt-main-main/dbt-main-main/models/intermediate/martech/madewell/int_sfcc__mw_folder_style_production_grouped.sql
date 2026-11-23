{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
int_style_folder_production As (
    SELECT DISTINCT STYLE, FOLDER_ID
    FROM {{ ref('int_sfcc__mw_folder_style_production') }}
),

int_style_folder_production_grouped As (
    SELECT 
        STYLE,
        LISTAGG(REPLACE(REPLACE(FOLDER_ID,'-',' '),'|','>'),',') AS CAT_ID
    FROM int_style_folder_production
    GROUP BY STYLE
)

SELECT * FROM int_style_folder_production_grouped