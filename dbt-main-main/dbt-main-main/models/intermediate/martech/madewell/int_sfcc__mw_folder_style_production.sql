{{
    config(
        materialized='table'
    )
}}

WITH
stg_folder_style_production AS (
    SELECT
        SPLIT(STYLE_COLOR,'_')[0] AS STYLE,
        FOLDER_ID
    FROM {{ ref('stg_sfcc__mw_folder_style_production') }}
)

SELECT * FROM stg_folder_style_production