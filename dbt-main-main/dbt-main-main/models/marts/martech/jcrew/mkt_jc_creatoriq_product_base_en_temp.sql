{{
    config(
        materialized='table'
    )
}}

with
jc_style_color_images AS (
    SELECT
        STYLE_COLOR,
        EIEC,
        ONFIGM,
        CASE
            WHEN ONFIGS!='' AND NVL(SPLIT(ONFIGS,',')[0],'')!='' THEN SPLIT(ONFIGS,',')[0]
            ELSE ''
        END AS IMAGE_LINK_ADDL_1,
        CASE
            WHEN ONFIGS!='' AND NVL(SPLIT(ONFIGS,',')[1],'')!='' THEN SPLIT(ONFIGS,',')[1]
            ELSE ''
        END AS IMAGE_LINK_ADDL_2,
        CASE
            WHEN ONFIGS!='' AND NVL(SPLIT(ONFIGS,',')[2],'')!='' THEN SPLIT(ONFIGS,',')[2]
            ELSE ''
        END AS IMAGE_LINK_ADDL_3,
    FROM {{ ref('int_cpr__akamai__jc_style_color') }}
),

mkt_jc_product_base_en AS (
    SELECT *
    FROM {{ ref('mkt_jc_product_base_en') }}
),

int_cpr_jc_lilly AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_lily_attributes') }}
),

int_jc_mirakl AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_mirakl_sku') }}
),

mkt_creator_iq AS (
    SELECT
        A.TITLE AS Title,
        REPLACE(A.TITLE, ' ', '-') AS URL_handle,
        A."DESC" AS Description,
        COALESCE(A.MERCHATTRCHOICES_BRAND, 'J.CREW') AS Vendor,
        A.PRODUCT_TYPE AS Product_category,
        A.PRODUCT_TYPE AS Type,
        REPLACE(
            ARRAY_TO_STRING(
                FILTER(
                    ARRAY_CONSTRUCT(
                        B.BACK_STYLE, B.COLOR_FAMILY, B.COVERAGE, B.DENIM_COLOR, B.DENIM_WASH, B.DETAILS, B.EMBELLISHMENTS, B.FABRIC_CONTENT, B.FABRIC_QUALITY, B.FIT, B.HEEL_HEIGHT,
                        B.LENGTH, B.MATERIAL, B.PATTERN, B.NECK_STYLE, B.OCCASION, B.RISE, B.SLEEVE_LENGTH, B.SLEEVE_STYLE, B.STRAP_DETAIL, B.STRETCH, B.STYLE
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
        A.SKU AS SKU,
        A.VARIANT AS Barcode,
        'color' AS Option1_name,
        A.COLOR AS Option1_value,
        'size' AS Option2_name,
        A.SIZE AS Option2_value,
        ROUND(A.SALE, 2) AS Price,
        ROUND(A.PRICE, 2) AS compare_at_price,
        ROUND(A.COST, 2) AS Cost_per_item,
        true AS Charge_tax,
        'shopify' AS Inventory_tracker,
        A.OH AS Inventory_quantity,
        'deny' AS Continue_selling_when_out_of_stock,
        NULL::NUMBER AS Weight_value,
        NULL::VARCHAR AS Weight_unit_for_display,
        true AS Requires_shipping,
        'manual'::VARCHAR AS Fulfillment_service,
        A.IMAGE_LINK AS Product_image_URL,
        '1' AS Image_position,
        A.TITLE AS Image_alt_text,
        ARRAY_TO_STRING(
            TRANSFORM(
                FILTER(
                    ARRAY_CONSTRUCT(C.EIEC, C.ONFIGM, C.IMAGE_LINK_ADDL_1, C.IMAGE_LINK_ADDL_2, C.IMAGE_LINK_ADDL_3),
                    X -> X IS NOT NULL AND TRIM(X::STRING) <> ''
                ),
                X -> 'https://www.jcrew.com/s7-img-facade/' || X::STRING || '?$crop1254$'
            ),
            ', '
        ) AS Variant_image_URL,
        CASE
            WHEN A.SKU IN ('999999508', '999999509') THEN true
            ELSE false
        END AS Gift_card,
        A.TITLE AS SEO_title,
        A."DESC" AS SEO_description,
        A.COLOR_FAMILY_DESC AS Color,
        A.GOOGLE_PRODUCT_CATEGORY AS Google_Shopping_Google_product_category,
        A.GENDER AS Google_Shopping_Gender,
        A.AGE_GROUP AS Google_Shopping_Age_group,
        A.MPN AS Google_Shopping_Manufacturer_part_number_MPN,
        NULL AS Google_Shopping_Ad_group_name,
        NULL AS Google_Shopping_Ads_labels,
        A.CONDITION AS Google_Shopping_Condition,
        NULL AS Google_Shopping_Custom_product,
        A.CUSTOM_LABEL AS Google_Shopping_Custom_label_0,
        NULL AS Google_Shopping_Custom_label_1,
        NULL AS Google_Shopping_Custom_label_2,
        NULL AS Google_Shopping_Custom_label_3,
        NULL AS Google_Shopping_Custom_label_4
    FROM mkt_jc_product_base_en A
    LEFT JOIN int_cpr_jc_lilly B ON A.SKU=B.EAN_UPC
    LEFT JOIN jc_style_color_images C ON (A.ITEM_GROUP_ID || '_' || A.COLOR_CD)=C.STYLE_COLOR 
    LEFT JOIN int_jc_mirakl D ON A.ITEM_GROUP_ID=D.STYLE
    WHERE D.STYLE IS NULL
    ORDER BY A.ITEM_GROUP_ID,A.COLOR_CD
)

SELECT * FROM mkt_creator_iq