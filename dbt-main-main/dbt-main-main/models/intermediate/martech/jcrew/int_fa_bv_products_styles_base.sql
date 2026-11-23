{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

with int_canonical_cat_style_cte as (
    SELECT DISTINCT STYLE, COMBINED_CANONICAL_CATEGORY_ID
    FROM {{ ref('int_cpr__fa_canonical_cat_style_base') }}
)
, int_site_elig_bv_cte AS (
    SELECT DISTINCT STYLE
    FROM {{ ref('int_cpr__fa_site_elig_bv')}}
)
, int_category_export_mixed_style_cte AS (
    SELECT DISTINCT STYLE
    FROM {{ ref('int_sfcc__fa_category_export_mixed')}}
)
, int_mif_dropship_inv AS (
    SELECT STYLE
            , GTIN
            , GTIN_AS_UPC
    FROM {{ ref('int_mif__jc_dropship_inventory') }} di1
)
, int_site_elig_bv AS (
    SELECT STYLE
        ,LISTAGG('00' || SKU,'|' ) WITHIN GROUP (ORDER BY SKU) AS EANs
        ,'<EANs>' || (LISTAGG('<EAN>' || '00' || SKU || '</EAN>' ,'' ) WITHIN GROUP (ORDER BY SKU ASC)) || '</EANs>' AS EAN_AS_XML
        ,COALESCE(MAX(US_LIST_PRICE),0.00) AS ATTRIBUTE_HIGHEST_PRICE
        ,COALESCE(MIN(US_SALE_PRICE),0.00) AS ATTRIBUTE_LOWEST_PRICE
        ,COALESCE(SUM(OH + OO), 0) AS ATTRIBUTE_INVENTORY
        ,CASE WHEN ATTRIBUTE_HIGHEST_PRICE != ATTRIBUTE_LOWEST_PRICE THEN FALSE ELSE TRUE END AS ATTRIBUTE_FULL_PRICE_PRODUCT
        ,'<Attribute id=\"highestPrice\"><Value>' || ATTRIBUTE_HIGHEST_PRICE || '</Value></Attribute>' AS ATTRIBUTE_HIGHEST_PRICE_XML
        ,'<Attribute id=\"lowestPrice\"><Value>' || ATTRIBUTE_LOWEST_PRICE || '</Value></Attribute>' AS ATTRIBUTE_LOWEST_PRICE_XML
        ,'<Attribute id=\"inventory\"><Value>' || ATTRIBUTE_INVENTORY || '</Value></Attribute>' AS ATTRIBUTE_INVENTORY_XML
        ,'<Attribute id=\"fullPriceProduct\"><Value>' || lower(ATTRIBUTE_FULL_PRICE_PRODUCT) || '</Value></Attribute>' AS ATTRIBUTE_FULL_PRICE_PRODUCT_XML
    FROM {{ ref('int_cpr__fa_site_elig_bv') }}
    GROUP BY STYLE
)
, int_style_driver as (
    SELECT ccs1.STYLE
    FROM int_canonical_cat_style_cte ccs1
    inner join int_site_elig_bv_cte sebv1 ON ccs1.STYLE = sebv1.STYLE
    where (NVL(combined_canonical_category_id,'') like '%/categories/%' 
    OR NVL(combined_canonical_category_id,'') not like '%/features/%')
    UNION
    SELECT STYLE
    FROM int_category_export_mixed_style_cte
)
SELECT pbs2.STYLE
        , CASE WHEN mdi1.GTIN IS NOT NULL THEN mdi1.GTIN
            WHEN pbs1.EANs IS NOT NULL THEN pbs1.EANs
            ELSE NULL
        END AS UPCs_OR_EANs
        , CASE WHEN mdi1.GTIN IS NOT NULL THEN mdi1.GTIN_AS_UPC
            WHEN pbs1.EANs IS NOT NULL THEN pbs1.EAN_AS_XML
            ELSE NULL
        END AS UPCs_OR_EANs_XML
        , CASE WHEN mdi1.GTIN IS NOT NULL THEN 'GTIN'
                WHEN pbs1.EANs IS NOT NULl THEN 'EAN'
            ELSE NULL
        END AS SKU_SOURCE
        , pbs1.ATTRIBUTE_HIGHEST_PRICE
        , pbs1.ATTRIBUTE_LOWEST_PRICE
        , pbs1.ATTRIBUTE_INVENTORY
        , pbs1.ATTRIBUTE_FULL_PRICE_PRODUCT
        , pbs1.ATTRIBUTE_HIGHEST_PRICE_XML
        , pbs1.ATTRIBUTE_LOWEST_PRICE_XML
        , pbs1.ATTRIBUTE_INVENTORY_XML
        , pbs1.ATTRIBUTE_FULL_PRICE_PRODUCT_XML
from int_style_driver pbs2
LEFT OUTER JOIN int_mif_dropship_inv mdi1
on pbs2.STYLE = mdi1.STYLE
LEFT OUTER JOIN int_site_elig_bv pbs1
on pbs2.STYLE = pbs1.STYLE

