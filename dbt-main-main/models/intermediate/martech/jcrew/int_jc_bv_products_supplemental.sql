{{
    config(
        materialized='table'
    )
}}

WITH source_akami_style_color as (
    SELECT AKAMI_STYLE AS STYLE
            , IMAGE_LINK
            , IMAGE_URL AS IMAGE_URL_XML
            , STYLE_SUPPLEMENTAL_EXTERNAL_XML
    FROM {{ ref('int_cpr__akamai__jc_style_color_bv') }} scbv1
    WHERE NOT EXISTS(SELECT 1 FROM {{ ref('int_cpr__jc_canonical_mixed_cat_bv') }} bvp1 WHERE scbv1.AKAMI_STYLE = bvp1.STYLE  )
)
SELECT  STYLE
        , STYLE_SUPPLEMENTAL_EXTERNAL_XML
        , IMAGE_LINK
        , IMAGE_URL_XML
        , '<Product>' || STYLE_SUPPLEMENTAL_EXTERNAL_XML || IMAGE_URL_XML || '</Product>' AS PRODUCT_XML
FROM source_akami_style_color
