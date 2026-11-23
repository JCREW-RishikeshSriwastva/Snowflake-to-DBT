{{
    config(
        materialized='table'
    )
}}

with
mw_style_color_images AS (
    SELECT
        STYLE_COLOR,
        EIEC,
        ONFIG,
        CASE
            WHEN SHOTS!='' AND NVL(SPLIT(SHOTS,',')[0],'')!='' THEN SPLIT(SHOTS,',')[0]
            ELSE ''
        END AS IMAGE_LINK_ADDL_1,
        CASE
            WHEN SHOTS!='' AND NVL(SPLIT(SHOTS,',')[1],'')!='' THEN SPLIT(SHOTS,',')[1]
            ELSE ''
        END AS IMAGE_LINK_ADDL_2,
        CASE
            WHEN SHOTS!='' AND NVL(SPLIT(SHOTS,',')[2],'')!='' THEN SPLIT(SHOTS,',')[2]
            ELSE ''
        END AS IMAGE_LINK_ADDL_3,
    FROM {{ ref('int_akamai_mif__mw_style_color_images') }}
),

mkt_mw_product_base_en AS (
    SELECT SHORT_DESCRIPTION,SFCC_DESCRIPTION,THIRDDPARTYBRAND,PRODUCT_TYPE,AVAILABILITY,ID,GTIN,COLOR,SIZE,SALE_PRICE,PRICE,COST,SELLABLE_OH_US,IMAGE_LINK,COLOR_FAMILY_DESC,GENDER,AGE_GROUP,MPN_2,CONDITION,ITEM_GROUP_ID,COLOR_CD
    FROM {{ ref('mkt_mw_product_base_en') }} A
    union
    SELECT SHORT_DESCRIPTION,SFCC_DESCRIPTION,THIRDDPARTYBRAND,PRODUCT_TYPE,AVAILABILITY,ID,GTIN,COLOR,SIZE,SALE_PRICE,PRICE,COST,SELLABLE_OH_US,IMAGE_LINK,COLOR_FAMILY_DESC,GENDER,AGE_GROUP,MPN_2,CONDITION,ITEM_GROUP_ID,COLOR_CD
    FROM {{ ref('mkt_mw_product_upcoming_base_en') }} B
    WHERE NOT EXISTS (
        SELECT 1
        FROM {{ ref('mkt_mw_product_base_en') }} C 
        WHERE B.ID=C.ID
    )
),

int_cpr_mw_lilly AS (
    SELECT *
    FROM {{ ref('int_cpr__mw_lily_attributes') }}
),

int_mw_mirakl AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style_marketplace') }}
),

mkt_creator_iq AS (
    SELECT
        A.SHORT_DESCRIPTION AS TITLE,
        REPLACE(A.SHORT_DESCRIPTION, ' ', '-') AS URL_handle,
        A.SFCC_DESCRIPTION AS DESCRIPTION,
        COALESCE(A.THIRDDPARTYBRAND, 'MADEWELL') AS Vendor,
        A.PRODUCT_TYPE AS Product_category,
        A.PRODUCT_TYPE AS Type,
        REPLACE(
            ARRAY_TO_STRING(
                FILTER(
                    ARRAY_CONSTRUCT(
                        B.BACK_STYLE, B.COLOR_FAMILY, B.COVERAGE, B.DENIM_COLOR, B.DENIM_WASH, B.DETAILS, B.EMBELLISHMENTS, B.FABRIC_CONTENT, B.FABRIC_QUALITY, B.FIT, B.HEEL_HEIGHT,
                        B.LENGTH, B.MATERIAL, B.PATTERN_PRINTS, B.NECK_STYLE, B.OCCASION, B.RISE, B.SLEEVE_LENGTH, B.SLEEVE_STYLE, B.STRAP_DETAIL, B.STRETCH, B.STYLE
                    ),
                    x -> x IS NOT NULL AND TRIM(x::STRING) <> ''
                ),
                ','
            ),
            ',',
            ', '
        ) AS Tags,
        true AS Published_on_online_store,
        CASE
            WHEN A.AVAILABILITY IN ('in stock','preorder')  THEN 'active'
            ELSE 'archived' 
        END AS STATUS,
        A.ID AS SKU,
        A.GTIN AS Barcode,
        'color' AS Option1_name,
        A.COLOR AS Option1_value,
        'size' AS Option2_name,
        A.SIZE AS Option2_value,
        ROUND(A.SALE_PRICE, 2) AS Price,
        ROUND(A.PRICE, 2) AS compare_at_price,
        ROUND(A.COST, 2) AS Cost_per_item,
        true AS Charge_tax,
        'shopify' AS Inventory_tracker,
        A.SELLABLE_OH_US AS Inventory_quantity,
        'deny' AS Continue_selling_when_out_of_stock,
        NULL::NUMBER AS Weight_value,
        NULL::VARCHAR AS Weight_unit_for_display,
        true AS Requires_shipping,
        'manual'::VARCHAR AS Fulfillment_service,
        A.IMAGE_LINK AS Product_image_URL,
        '1' AS Image_position,
        A.SHORT_DESCRIPTION AS Image_alt_text,
        ARRAY_TO_STRING(
            TRANSFORM(
                FILTER(
                    ARRAY_CONSTRUCT(C.EIEC, C.ONFIG, C.IMAGE_LINK_ADDL_1, C.IMAGE_LINK_ADDL_2, C.IMAGE_LINK_ADDL_3),
                    X -> X IS NOT NULL AND TRIM(X::STRING) <> ''
                ),
                X -> 'https://www.madewell.com/images/' || X::STRING || '?hei=1280'
            ),
            ', '
        ) AS Variant_image_URL,
        CASE
            WHEN A.ID IN ('99101566093', '99101776410') THEN true
            ELSE false
        END AS Gift_card,
        A.SHORT_DESCRIPTION AS SEO_title,
        A.SFCC_DESCRIPTION AS SEO_description,
        A.COLOR_FAMILY_DESC AS Color,
        A.PRODUCT_TYPE AS Google_Shopping_Google_product_category,
        A.GENDER AS Google_Shopping_Gender,
        A.AGE_GROUP AS Google_Shopping_Age_group,
        A.MPN_2 AS Google_Shopping_Manufacturer_part_number_MPN,
        NULL AS Google_Shopping_Ad_group_name,
        NULL AS Google_Shopping_Ads_labels,
        A.CONDITION AS Google_Shopping_Condition,
        NULL AS Google_Shopping_Custom_product,
        CASE
            WHEN CONTAINS(LOWER(A.PRODUCT_TYPE),'swim') THEN 'Swimwear'
            ELSE ''
        END AS Google_Shopping_Custom_label_0,
        NULL AS Google_Shopping_Custom_label_1,
        NULL AS Google_Shopping_Custom_label_2,
        NULL AS Google_Shopping_Custom_label_3,
        NULL AS Google_Shopping_Custom_label_4
    FROM mkt_mw_product_base_en A
    LEFT JOIN int_cpr_mw_lilly B ON A.ID=B.EAN_UPC
    LEFT JOIN mw_style_color_images C ON (A.ITEM_GROUP_ID || '_' || A.COLOR_CD)=C.STYLE_COLOR 
    LEFT JOIN int_mw_mirakl D ON A.ITEM_GROUP_ID=D.STYLE
    WHERE D.IS_MARKETPLACE='N'
    ORDER BY A.ITEM_GROUP_ID,A.COLOR_CD
)

SELECT * FROM mkt_creator_iq
