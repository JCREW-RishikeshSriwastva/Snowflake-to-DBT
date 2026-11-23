with source_jc_product_base_en as (
    SELECT *
    FROM {{ ref('mkt_fa_product_base_en_wrap')}}
)
, int_cat_style as (
    -- need to pivot the set below into 1 row with columns
    SELECT DISTINCT STYLE, CATEGORY, CATEGORY2, CATEGORY3, BC_CAT, BC_SUBCAT , COALESCE(IS_NEW_ARRIVAL, 'N') AS IS_NEW_ARRIVAL
    FROM {{ ref('int_cpr__fa_canonical_category') }}
)
, int_bv_ratings as (
    SELECT STYLE AS BV_STYLE
            ,round(AVERAGE_USER_RATING, 2) as AVERAGE_USER_RATING
            ,TOTAL_REVIEWS
    FROM {{ ref('int_mif__jc_bv_ratings')}}
)
, source_jc_mirakl_sku as (
      -- style
    SELECT STYLE AS MIRAKL_STYLE
        , 'Y' AS IS_MARKETPLACE
    FROM {{ ref('int_cpr__jc_mirakl_sku')}}
)
, source_akami_style_color as (
    -- style_color
    SELECT DISTINCT AKAMI_STYLE
            ,AKAMI_COLOR
            ,HAS_EIEC
            ,HAS_ONFIG
            ,IMAGE_LINK_ADDL1 AS IMAGE_LINK_ADDL1
            ,IMAGE_LINK_ADDL2 AS IMAGE_LINK_ADDL2
            ,IMAGE_LINK_ADDL3 AS IMAGE_LINK_ADDL3
            ,IMAGE_LINK_ONFIG
            ,IMAGE_LINK
    FROM (
        SELECT  split(STYLE_COLOR, '_') AS SC_SPLIT
                ,SC_SPLIT[0]::varchar AS AKAMI_STYLE
                ,SC_SPLIT[1]::varchar AS AKAMI_COLOR
                ,STYLE_COLOR
                ,EIEC
                ,ONFIGM
                ,IFF(EIEC IS NOT NULL AND EIEC != '', TRUE, FALSE) AS HAS_EIEC
                ,IFF(ONFIGM IS NOT NULL AND ONFIGM != '', TRUE, FALSE) AS HAS_ONFIG    
                ,SPLIT(ONFIGS, ',') as ONFIGS_SPLIT
                ,CASE LEN(ONFIGS_SPLIT[0]) WHEN 0 THEN NULL ELSE ONFIGS_SPLIT[0]::varchar END AS ADDL_IMAGE_1
                ,CASE LEN(ONFIGS_SPLIT[1]) WHEN 0 THEN NULL ELSE ONFIGS_SPLIT[1]::varchar END AS ADDL_IMAGE_2
                ,CASE LEN(ONFIGS_SPLIT[2]) WHEN 0 THEN NULL ELSE ONFIGS_SPLIT[2]::varchar END AS ADDL_IMAGE_3
                ,'https://www.jcrew.com/s7-img-facade/' || ADDL_IMAGE_1 || '?hei=1000&crop=0,0,800,0' AS IMAGE_LINK_ADDL1
                ,'https://www.jcrew.com/s7-img-facade/' || ADDL_IMAGE_2 || '?hei=1000&crop=0,0,800,0' AS IMAGE_LINK_ADDL2
                ,'https://www.jcrew.com/s7-img-facade/' || ADDL_IMAGE_3 || '?hei=1000&crop=0,0,800,0' AS IMAGE_LINK_ADDL3
                ,CASE WHEN HAS_ONFIG = TRUE THEN 'https://www.jcrew.com/s7-img-facade/' || EIEC || '_m?hei=1000&crop=0,0,800,0' ELSE NULL END AS IMAGE_LINK_ONFIG
                ,'https://www.jcrew.com/s7-img-facade/' || EIEC || '?hei=1000&crop=0,0,800,0' AS IMAGE_LINK
        FROM {{ ref('int_cpr__akamai__jc_style_color') }}
        
    )
)
-- 53 columns below
, source_transformed_cte as (
    SELECT
        base1.SKU AS ID	                    -- base model SKU
        ,base1.TITLE AS NAME                    -- as title     (base model)
        ,base1.DESC AS DESCRIPTION	        -- desc in base model
        ,base1.COLOR	                    -- color in base
        ,base1.SIZE	                        -- size in base
        ,base1.PRICE AS ORIGINAL_PRICE	    -- US_LIST_PRICE AS PRICE in base
        ,base1.SALE AS PRICE   -- price in base - check this again with live data
        ,CASE WHEN base1.PRICE != base1.SALE AND contains(base1.SALE, '.99') THEN 'Y' ELSE 'N' END AS ON_SALE	        -- on_sale not in base
        ,base1.GENDER2 AS GENDER	            -- (base model gender2) - added recently
        ,cats1.CATEGORY
        ,cats1.CATEGORY2
        ,cats1.CATEGORY3
        ,cats1.BC_CAT AS BC_CAT	            --(BC_CAT from int_cpr__jc_canconical_cat_style)
        ,cats1.BC_SUBCAT AS BC_SUBCAT        --(BC_SUBCAT from int_cpr__jc_canconical_cat_style)
        ,COALESCE(cats1.IS_NEW_ARRIVAL,'N') AS IS_NEW_ARRIVALS  -- is_new_arrivals	        -- need this one
        ,base1.OH AS inventory	                -- verified if OH works - OH works, so good
        ,base1.ITEM_GROUP_ID as STYLE	            -- style in base - check with sumit if will work
        ,base1.LINK AS LINK	
        ,ak1.IMAGE_LINK AS IMAGE_LINK
        ,ak1.IMAGE_LINK_ONFIG AS IMAGE_LINK_ONFIG -- image_link_onfig	
        ,'Factory' AS  BRAND	
        ,base1.IS_PROMO AS is_promo	     -- can skip this one since promo data old - use null for now, but need to check the source file
        ,IFF(base1.AVAILABILITY = 'in stock','Y', 'N') AS IS_AVAILABLE	-- base model availability if in stock then is+avail = 'Y' else 'N'
        ,base1.IS_BACKORDERED as IS_BACKORDER                         --	base model is_backorder I added thru models
        ,bvr1.AVERAGE_USER_RATING                         AS BV_RATING -- bv_rating -- int_mif__jc_bv_ratings - style as key
        ,bvr1.TOTAL_REVIEWS                               AS BV_COUNT  -- bv_count -- int_mif__jc_bv_ratings - style as key
        ,base1.INVENTORY_DEBUT_DATE AS  DEBUT_DATE	        --release_date in base model
        ,CASE WHEN mk1.MIRAKL_STYLE IS NOT NULL THEN mk1.IS_MARKETPLACE ELSE 'N' END AS IS_MARKETPLACE    -- is_marketplace	-- mirakl.tab - use style to set value        
        ,base1.STYLED_WITH                    -- styled_with
        ,base1.STYLED_WITH_BASE               -- styled_with_base	
        ,base1.IS_FINAL_SALE                  -- is_final_sale	
        ,base1.EXCLUDE_PROMO AS IS_EXCLUDE_PROMO    -- is_exclude_promo	
        ,coalesce(base1.IS_SUSTAINABLE,'N') AS IS_SUSTAINABLE       -- is_sustainable	    -- int_bluecore__jc, source_jc_style_attributes - style is key
        ,coalesce(base1.IS_FAIRTRADE, 'N') AS IS_FAIRTRADE       -- is_fairtrade	        -- int_bluecore__jc, source_jc_style_attributes - style is key
        ,coalesce(base1.IS_ORGANIC, 'N') AS IS_ORGANIC             -- is_organic	        -- int_bluecore__jc, source_jc_style_attributes - style is key
        ,coalesce(base1.IS_RECYCLED, 'N') AS IS_RECYCLED          -- is_recycled	        -- int_bluecore__jc, source_jc_style_attributes - style is key
        ,NULL AS PROMO_CODE	
        ,base1.BASE_STYLE_TITLE AS BASE_STYLE_TITLE                 -- base_style_title        
        ,CONCAT(UPPER(LEFT(replace(cats1.BC_SUBCAT, '-', ' '), 1)), LOWER(SUBSTRING(replace(cats1.BC_SUBCAT, '-', ' '), 2))) AS CUSTOMER_FACING_CATEGORY            -- customer_facing_category	
        ,COALESCE(base1.COST, 0.00)             AS COST
        ,base1.COLOR_CD         AS COLOR_CODE    -- color_code	
        ,CASE WHEN ak1.AKAMI_STYLE IS NOT NULL THEN ak1.IMAGE_LINK_ADDL1 ELSE NULL END AS IMAGE_LINK_ADDL_1    -- image_link_addl_1	
        ,CASE WHEN ak1.AKAMI_STYLE IS NOT NULL THEN ak1.IMAGE_LINK_ADDL2 ELSE NULL END AS IMAGE_LINK_ADDL_2    -- image_link_addl_2	
        ,CASE WHEN ak1.AKAMI_STYLE IS NOT NULL THEN ak1.IMAGE_LINK_ADDL3 ELSE NULL END AS IMAGE_LINK_ADDL_3    -- image_link_addl_3	
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_CURATED ELSE false END AS IS_CURATED_BADGE -- is_curated_badge	        -- int_cpr__jc_badgeable_products - IS_CURATED
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_NEW_STYLE ELSE false END AS IS_NEW_STYLE_BADGE    -- is_new_style_badge	    -- int_cpr__jc_badgeable_products - IS_NEW_STYLE
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_NEW_COLOR ELSE false END AS IS_NEW_COLOR_BADGE -- is_new_color_badge	    -- int_cpr__jc_badgeable_products - IS_NEW_COLOR
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_BEST_SELLER ELSE false END AS IS_BEST_SELLER_BADGE -- is_best_seller_badge	    -- int_cpr__jc_badgeable_products - IS_BEST_SELLER
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_TOP_RATED ELSE false END AS IS_TOP_RATED_BADGE -- is_top_rated_badge	    -- int_cpr__jc_badgeable_products - IS_TOP_RATED
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_NEW_TO_SALE ELSE false END AS IS_NEW_TO_SALE_BADGE -- is_new_to_sale_badge	    -- int_cpr__jc_badgeable_products - IS_NEW_TO_SALE
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_FURTHER_REDUCED ELSE false END AS IS_FURTHER_REDUCED_BADGE -- is_further_reduced_badge	-- int_cpr__jc_badgeable_products - IS_FURTHER_REDUCED
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_NEW_LAST_2_WEEKS ELSE false END AS IS_NEW_LAST_2_WEEKS   -- is_new_last_2_weeks	    -- int_cpr__jc_badgeable_products - IS_NEW_LAST_2_WEEKS
        ,CASE WHEN base1.PRODUCT_CODE IS NOT NULL THEN base1.IS_NEW_LAST_4_WEEKS ELSE false END AS IS_NEW_LAST_4_WEEKS -- is_new_last_4_weeks      -- int_cpr__jc_badgeable_products - IS_NEW_LAST_4_WEEKS
FROM source_jc_product_base_en base1
LEFT OUTER JOIN int_cat_style cats1
ON base1.ITEM_GROUP_ID = cats1.STYLE
LEFT OUTER JOIN int_bv_ratings bvr1
ON bvr1.BV_STYLE = base1.ITEM_GROUP_ID
LEFT OUTER JOIN source_akami_style_color ak1
ON ak1.AKAMI_STYLE = base1.ITEM_GROUP_ID
AND ak1.AKAMI_COLOR = base1.COLOR_CD
LEFT OUTER JOIN source_jc_mirakl_sku mk1
ON mk1.MIRAKL_STYLE = base1.ITEM_GROUP_ID
)
select *
from source_transformed_cte