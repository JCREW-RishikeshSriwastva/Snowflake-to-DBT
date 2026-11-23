{{
    config(
        materialized='table'
    )
}}

WITH stg_site_controler AS (
    SELECT
        BRAND,
        SITE,
        EDITION
    FROM {{ ref('stg_cpr__jc_site_controler') }}
    ORDER BY BRAND,SITE
)

SELECT * FROM stg_site_controler