{{
    config(
        materialized='table',
        unique_key='EAN_UPC'
    )
}}

WITH stg_sku_plan AS (
    SELECT
        STYLE_EDITION,
        STYLE,
        EAN_UPC,
        VARIANT,
        EDITION,
        CNTX_DT,
        LOAD_DT
    FROM {{ ref('stg_cpr__jc_sku_plan') }} A
    WHERE (A.EDITION = (SELECT EDITION FROM {{ ref('int_cpr__jc_site_controler') }} WHERE SITE='LIVE' AND BRAND='JCREW') 
            OR A.EDITION = (SELECT EDITION FROM {{ ref('int_cpr__jc_site_controler') }} WHERE SITE='PREVIEW' AND BRAND='JCREW'))
)

SELECT * FROM stg_sku_plan