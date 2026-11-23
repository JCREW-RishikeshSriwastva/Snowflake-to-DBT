WITH stg_folder_style_production AS (
    SELECT *
    FROM {{ source('src_mw_sfcc_raw', 'folder_style_production_mw') }}
)


SELECT * FROM stg_folder_style_production