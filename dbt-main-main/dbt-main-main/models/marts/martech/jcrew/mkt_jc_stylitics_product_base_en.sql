{{
    config(
        materialized='table',
        unique_key='sku'
    )
}}

WITH
mkt_product_base_alldesc AS (
    SELECT sku,title,desc,google_product_category,link,ca_link,image_link,condition,price,sale,ca_price,ca_sale,brand,mpn,item_group_id,
    gender,age_group,color,size,availability,ca_availability,cog,adwords_redirect,image_link_ext,size_type,availability_date,variant,custom_label,sku_sale,
    merchattrchoices_brand,styled_with_skus,is_final_sale,ship_restricted,base_style,label,style_occasion,style_occasion_2,color_cd,oh,oo,oh_intl,br_flag
    FROM {{ ref('mkt_jc_product_base_en_alldesc') }}
    UNION
    SELECT sku,title,desc,google_product_category,link,ca_link,image_link,condition,price,sale,ca_price,ca_sale,brand,mpn,item_group_id,
    gender,age_group,color,size,availability,ca_availability,cog,adwords_redirect,image_link_ext,size_type,availability_date,variant,custom_label,sku_sale,
    merchattrchoices_brand,styled_with_skus,is_final_sale,ship_restricted,base_style,label,style_occasion,style_occasion_2,color_cd,oh,oo,oh_intl,br_flag
    FROM {{ ref('mkt_jc_product_upcoming_base_en_alldesc') }}
),

int_style_color_image AS (
    SELECT *
    FROM {{ ref('int_cpr__akamai__jc_style_color') }}
),

int_jc_mirakl AS (
    SELECT
        style,
        'Y' AS is_marketplace
    FROM {{ ref('int_cpr__jc_mirakl_sku') }}
),

int_cpr_sku_attributes AS (
    SELECT
        STYLE AS SKU_ID,
        IS_FINAL_SALE
    FROM {{ ref('int_cpr__jc_style_attributes') }}
),

mkt_stylytics_product_base AS (
    SELECT 
        A.sku,
        A.variant,
        A.item_group_id AS style,
        CASE
            WHEN NVL(A.label,'')!='' THEN A.label
            ELSE 'Regular'
        END AS size_type,
        CASE 
            WHEN A.item_group_id!=A.base_style THEN A.base_style
            ELSE ''
        END AS base_style,
        A.color AS color_code,
        SUBSTR(A.variant,1,5) || '_' || SUBSTR(A.variant,6,6) AS colorway,
        A.price,
        A.ca_price,
        A.sale AS sale_price,
        A.ca_sale AS ca_sale_price,
        A.title,
        A.desc AS description,
        A.link AS url,
        CASE 
            WHEN NVL(A.ca_price,-1)=-1 OR NVL(A.ca_sale,-1)=-1 THEN ''
            ELSE A.ca_link
        END AS ca_url,
        CASE 
            WHEN NVL(C.eiec,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/'||C.eiec||'?$crop1254$'
            ELSE A.image_link
        END AS image_url,
        CASE 
            WHEN NVL(C.onfigm,'')!='' THEN 'https://www.jcrew.com/s7-img-facade/'||C.onfigm||'?$crop1254$'
            ELSE ''
        END AS image_url_onfig,
        REPLACE(A.image_link_ext,'"','') AS image_url_ext,
        A.gender,
        A.size,
        A.age_group AS age,
        A.google_product_category AS category,
        A.availability_date AS available_date,
        A.oh AS sku_oh_lynch_es,
        A.oh_intl AS sku_oh_lynch,
        A.oo AS sku_oo,
        A.availability,
        CASE 
            WHEN sku in ('999999508','999999509') THEN null
            WHEN NVL(br_flag,'')='Y' THEN 'true'
            ELSE 'false'
        END AS backorderable,
        D.is_final_sale,
        A.sku_sale AS clearance,
        NVL(A.styled_with_skus,'') AS styled_with,
        CASE 
            WHEN NVL(A.style_occasion,'')!='' AND NVL(A.style_occasion_2,'')!='' THEN A.style_occasion || ',' || A.style_occasion_2
            WHEN NVL(A.style_occasion,'')!='' THEN A.style_occasion
            WHEN NVL(A.style_occasion_2,'')!='' THEN A.style_occasion_2
            ELSE ''
        END AS style_occasion
    FROM mkt_product_base_alldesc A 
    LEFT JOIN int_jc_mirakl B ON A.item_group_id=B.style
    LEFT JOIN int_style_color_image C ON A.item_group_id||'_'||A.color_cd=C.style_color
    LEFT JOIN int_cpr_sku_attributes D ON A.sku=D.sku_id
    WHERE B.style is null
)

SELECT * FROM mkt_stylytics_product_base