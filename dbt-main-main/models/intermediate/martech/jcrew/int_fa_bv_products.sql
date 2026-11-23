{{
    config(
        materialized='table',
        pre_hook='{{ create_remove_special_chars_function() }}'        
    )
}}

WITH product_base_jc_styles AS (
    SELECT *
    FROM {{ ref('int_fa_bv_products_styles_base') }}
)
,int_style_urls AS (
    SELECT DISTINCT STYLE
            ,CANONICAL_URL
            ,STYLE_TITLE
            , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.remove_special_chars(STYLE_TITLE) AS STYLE_TITLE_MOD -- function has & at end of function to replace
            ,COALESCE(LONG_DESCRIPTION, '') AS LONG_DESCRIPTION
            ,'<ExternalId>' || STYLE || '</ExternalId>' AS EXTERNALID_XML
            ,'<ProductPageUrl>' || CANONICAL_URL || '</ProductPageUrl>' AS PRODUCTPAGEURL_XML --<<-- --> need to fix
            ,'<Name>' || STYLE_TITLE_MOD || '</Name>' AS NAME_XML
            ,{% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.remove_special_chars(LONG_DESCRIPTION) AS LONG_DESCRIPTION_MOD
            ,'<Description>' || COALESCE(LONG_DESCRIPTION_MOD, '') || '</Description>' AS DESCRIPTION_XML
            ,'<BrandExternalId>Factory</BrandExternalId>' AS BRANDEXTERNALID_XML
    FROM {{ ref('int_cpr__fa_canonical_mixed_cat_bv') }}
)
, source_akami_style_color as (
    SELECT AKAMI_STYLE
            , FINAL_EIEC
            , IMAGE_LINK
            , IMAGE_URL
            , STYLE_SUPPLEMENTAL_EXTERNAL_XML
    FROM {{ ref('int_cpr__akamai__jc_style_color_bv') }}
)
, int_product_hierarchy AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_product_hierarchy_bv') }}
)
, int_style_family AS (
    SELECT PRODUCT_ID
            , FAMILY_ID
            , '<Attribute id=\"BV_FE_FAMILY\"><Value>' || FAMILY_ID || '</Value></Attribute>' AS BV_FE_FAMILY_XML
            , '<Attribute id=\"BV_FE_EXPAND\"><Value>BV_FE_FAMILY:' || FAMILY_ID || '</Value></Attribute>' AS BV_FE_EXPAND_XML
    FROM {{ ref('int_sfcc__fa_style_family') }} issf1
    WHERE NOT EXISTS(SELECT 1 FROM int_product_hierarchy iph2 
    WHERE iph2.STYLE=issf1.PRODUCT_ID and MENS_SHORTS_PANTS = 1 )
)
SELECT pbs2.*
        , isu1.CANONICAL_URL
        , isu1.STYLE_TITLE
        , isu1.LONG_DESCRIPTION
        , isu1.EXTERNALID_XML
        , isu1.PRODUCTPAGEURL_XML
        , isu1.NAME_XML
        , isu1.DESCRIPTION_XML
        , isu1.BRANDEXTERNALID_XML
        , asc1.IMAGE_LINK
        , asc1.FINAL_EIEC
        , asc1.IMAGE_URL
        , dh1.DEPT
        , dh1.DEPT_NAME_XML
        , dh1.CAT_EXT_ID_XML
        , dh1.CAT_CD_M
        , dh1.CAT_NAME_M
        , isf1.FAMILY_ID
        , isf1.BV_FE_FAMILY_XML
        , isf1.BV_FE_EXPAND_XML
FROM product_base_jc_styles pbs2
LEFT OUTER JOIN int_style_urls isu1
on pbs2.STYLE = isu1.STYLE
-- LEFT OUTER JOIN int_mif_dropship_inv mdi1
-- on pbs2.STYLE = mdi1.STYLE
LEFT OUTER JOIN source_akami_style_color asc1
on pbs2.STYLE = asc1.AKAMI_STYLE
-- LEFT OUTER JOIN int_site_elig_bv pbs1
-- on pbs2.STYLE = pbs1.STYLE
LEFT OUTER JOIN int_product_hierarchy dh1
on pbs2.STYLE = dh1.STYLE
LEFT OUTER JOIN int_style_family isf1
on pbs2.STYLE = isf1.PRODUCT_ID