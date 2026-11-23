WITH stg_sfcc_mw_product_stage as (
      SELECT 
            ID,
            TITLE,
            DESCRIPTION,
            LINK,
            MOBILE_LINK,
            PRICE,
            SALE_PRICE,
            GOOGLE_PRODUCT_CATEGORY,
            BRAND,
            CONDITION,
            IMAGE_LINK,
            ADDITIONAL_IMAGE_LINK,
            SWATCH_IMAGE_LINK,
            PRODUCT_TYPE,
            SIZE,
            AVAILABILITY,
            AVAILABILITY_DATE,
            MPN,
            GTIN,
            PRD_ID,
            ITEM_GROUP_ID,
            GENDER,
            AGE_GROUP,
            COLOR,
            ADWORDS_REDIRECT,
            IMAGE_LINK_EXT,
            SIZE_TYPE,
            DEFAULT_COLOR_CODE,
            IS_FINAL_SALE,
            AVAILABLE_INVENTORY,
            ONLINE_FROM,
            FAMILY_ID,
            IS_MIRAKL,
            WASH,
            STYLE,
            STRETCH,
            RISE,
            CURVY
            -- TODO: Add column consumer_notice
     FROM {{ source('src_mw_sfcc_raw', 'mw_product_stage') }}
     WHERE 
            TO_DATE(_FIVETRAN_SYNCED) = (SELECT MAX(TO_DATE(_FIVETRAN_SYNCED)) FROM {{ source('src_mw_sfcc_raw', 'mw_product_stage') }})
)

SELECT 
    * 
FROM 
    stg_sfcc_mw_product_stage
