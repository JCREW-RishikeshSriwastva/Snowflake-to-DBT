{{
    config(
        materialized='view',
        unique_key='SKU'
    )
}}

WITH
stg_jc_sku_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_sku') }}
),

int_jc_image_link AS (
    SELECT *             
    FROM {{ ref('int_cpr__akamai_jc_image_link') }}
),

int_jc_sku_with_image_link AS (
    SELECT
        A.*,
        B.IMAGE_LINK,
        B.IMAGE_EXT
    FROM stg_jc_sku_raw A
    LEFT JOIN int_jc_image_link B ON A.STYLE||'_'||A.COLOR_CD=B.STYLE_COLOR
)

SELECT * FROM int_jc_sku_with_image_link