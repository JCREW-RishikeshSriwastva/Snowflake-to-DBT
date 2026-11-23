{{
    config(
        materialized='view',
        unique_key='product_id',
        tags=['cdp_product','cdp']
    )
}}
WITH
product_raw AS (
    SELECT * FROM {{ source('src_cdp_raw','product_mw') }}
    
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourceproductnumber
                ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
)

SELECT
    p.sourceproductnumber AS product_id,
    p.name AS product_name,
    p.parentdescription AS product_description,
    p.producturl AS product_url,
    p.imageurl AS image_url,
    p.parentproductnumber AS parent_product_id,
    p.sourcecategorynumber AS product_category_id,
    p.brandname AS brand,
    p.size,
    p.color,
    p.colordescription AS color_description,
    p.silhouette,
    p.pattern,
    p.customer,
    p.label,
    p.construction,
    p.upc_code,
    p.seasoncd AS season_code,
    p.season,
    p.seasonyear AS season_year,
    p.occasion,
    p.sustainability,
    p.priceposition AS price_position,
    p.merchfit AS merch_fit,
    p.marketplaceflag AS marketplace_flag,
    p.sleevelength AS sleeve_length,
    p.extendedsize AS extended_size,
    p.ingested_datetime AS last_updated_datetime
FROM
    product_raw AS p