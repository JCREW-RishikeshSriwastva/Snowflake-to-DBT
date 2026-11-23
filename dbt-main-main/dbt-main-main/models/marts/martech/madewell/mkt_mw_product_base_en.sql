{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH
int_sfcc_product AS (
    SELECT
        product.*,
        CASE
            WHEN NVL(shot.NAME,'')!='' THEN 'Y'
            ELSE 'N'
        END AS is_image_shot_exist
    FROM {{ ref('int_sfcc__mw_product') }} product
    LEFT JOIN {{ ref('stg_akamai__mw_shots') }} shot
    ON product.SHOT_NAME=shot.NAME
),

int_long_description AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style_description') }}
),

int_mif_mw_ext_attrib AS (
    SELECT *
    FROM {{ ref('int_mif__mw_product_ext_attrib') }}
),

int_sku_displayOn AS (
    SELECT *
    FROM {{ ref('int_cpr__jc_sku_displayOn') }}
),

int_mw_talkoot_attribute AS (
    SELECT *
    FROM {{ ref('int_mif__mw_style_talkoot') }}
),

mw_gift_card AS (
  SELECT  id,title,title as short_description, description, title as base_title
        , item_group_id as base_style,NULL::varchar as label, description as sfcc_description
        , description as sfcc_description_2,product_type,link,image_link,condition,price,sale_price
        , brand,mpn,item_group_id,gender,age_group,color
        , size,availability, NULL::integer as sellable_oh_us,'N' as is_backordered
        , '' as color_cd, NULL::varchar as color_name, NULL::varchar as color_family_desc
        , cost,link as adwords_redirect,image_link as image_link_ext
        , NULL::varchar as size_type,NULL::varchar as availability_date,NULL::varchar as gtin,NULL::varchar AS gtin_sku
        , NULL::varchar as custom_label,NULL::varchar as link_color_code,item_group_id as link_style
        , NULL::integer as bv_rating, NULL::integer as bv_count, 'Y' as is_image_shot_exist
        , NULL::varchar as family_id, NULL::varchar as default_color_code, NULL::varchar as ADDITIONAL_IMAGE_LINK
        , NULL::varchar as swatch_image_link
        , NULL::varchar as thirddpartybrand
        , NULL::varchar as country_ship_restrict
        , NULL::varchar as styled_with_skus
        , NULL::varchar as ship_method_restrict
        , NULL::varchar as displayon
        , NULL::varchar as mpn_2
        , NULL::varchar as online_from
        , NULL::varchar as is_final_sale
        , NULL::varchar as sfcc_google_product_category
        , NULL::varchar as sfcc_mobile_link
        , NULL::integer as sellable_oo_qty
        , NULL::timestamp_ntz as init_inventory_rcv_date
        , NULL::varchar as mw_sustainability_details
        , NULL::varchar as mw_fit_details
        , NULL::varchar as mw_material_and_care_details
        , NULL::varchar as consumer_notice
        , NULL::varchar as long_description_fit
        , NULL::varchar as long_description_tech
  FROM {{ ref('ref_mkt_mw_giftcards') }}
),

mkt_product_base AS (
    SELECT
        ID,
        TITLE,
        description.SHORT_DESCRIPTION AS SHORT_DESCRIPTION,
        description.LONG_DESCRIPTION AS DESCRIPTION,
        description.BASE_STYLE_SHORT_DESRIPTION AS BASE_TITLE,
        description.BASE_STYLE,
        description.LABEL,
        SFCC_DESCRIPTION,
        SFCC_DESCRIPTION_2,
        PRODUCT_TYPE,
        LINK,
        IMAGE_LINK,
        CONDITION,
        LIST_PRICE AS PRICE,
        CURR_PRICE AS SALE_PRICE,
        BRAND,
        ID AS MPN,
        ITEM_GROUP_ID,
        GENDER,
        'adult' AS AGE_GROUP,
        COLOR,
        SIZE,
        US_AVAILABILITY AS AVAILABILITY,
        SELLABLE_OH_US,
        IS_BACKORDERED,
        COLOR_CD,
        COLOR_NAME,
        COLOR_FAMILY_DESC,
        COST,
        ADWORDS_REDIRECT,
        IMAGE_LINK_EXT,
        SIZE_TYPE,
        AVAILABILITY_DATE,
        GTIN,
        product.GTIN_SKU,
        CASE
            WHEN LOWER(PRODUCT_TYPE) LIKE '%swim%' THEN 'Swimwear'
            ELSE ''
        END AS CUSTOM_LABEL,
        CASE
            WHEN CHARINDEX('_', SPLIT_PART(IMAGE_LINK, '/', -1)) > 0 THEN SPLIT_PART(SPLIT_PART(IMAGE_LINK, '/', -1), '_', 2) 
            ELSE ''
        END AS LINK_COLOR_CODE,
        CASE
            WHEN CHARINDEX('_', SPLIT_PART(IMAGE_LINK, '/', -1)) > 0 THEN SPLIT_PART(SPLIT_PART(IMAGE_LINK, '/', -1), '_', 1) 
            ELSE ''
        END AS LINK_STYLE,
        AVERAGE_USER_RATING AS BV_RATING,
        TOTAL_REVIEWS AS BV_COUNT,
        IS_IMAGE_SHOT_EXIST,
        FAMILY_ID,
        DEFAULT_COLOR_CODE,
        ADDITIONAL_IMAGE_LINK,
        SWATCH_IMAGE_LINK,
        THIRDDPARTYBRAND,
        COUNTRY_SHIP_RESTRICT,
        STYLED_WITH_SKUS,
        SHIP_METHOD_RESTRICT,
        DISPLAYON,
        product.MPN AS MPN_2,
        product.ONLINE_FROM,
        product.IS_FINAL_SALE,
        product.GOOGLE_PRODUCT_CATEGORY AS SFCC_GOOGLE_PRODUCT_CATEGORY,
        product.MOBILE_LINK AS SFCC_MOBILE_LINK,
        product.SELLABLE_OO_QTY,
        product.INIT_INVENTORY_RCV_DATE,
        talkoot.mw_sustainability_details,
        talkoot.mw_fit_details,
        talkoot.mw_material_and_care_details,
        product.consumer_notice,
        ext.LONG_DESCRIPTION_FIT,
        ext.LONG_DESCRIPTION_TECH 
    FROM int_sfcc_product product
    LEFT JOIN int_long_description description on product.ITEM_GROUP_ID=description.STYLE
    LEFT JOIN int_mif_mw_ext_attrib ext on product.ITEM_GROUP_ID=ext.STYLE
    LEFT JOIN int_sku_displayOn display on product.ID=display.SKU
    LEFT JOIN int_mw_talkoot_attribute talkoot on product.ITEM_GROUP_ID=talkoot.STYLE
    UNION
    SELECT * FROM mw_gift_card
)

SELECT * FROM mkt_product_base