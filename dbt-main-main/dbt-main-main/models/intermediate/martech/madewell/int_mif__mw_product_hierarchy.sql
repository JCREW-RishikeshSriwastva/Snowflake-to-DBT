{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
mw_product_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product') }}
),

mw_mh_division_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product_division') }}
),

mw_mh_department_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product_department') }}
),

mw_mh_productline_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product_line') }}
),

mw_mh_class_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product_class') }}
),

mw_mh_category_raw AS (
    SELECT *
    FROM {{ ref('stg_mif__mw_product_category') }}
),

stg_style_hierarchy_mw_raw AS (
    SELECT 
        TRIM(TRANSLATE(p.style, chr(10)||chr(11)||chr(13), ' ')) AS STYLE,
        TRIM(TRANSLATE(p.product_description, chr(10)||chr(11)||chr(13), ' ')) AS DESCRIPTION,
        TRIM(TRANSLATE(merchant_hier_div_cd, chr(10)||chr(11)||chr(13), ' ')) AS  DIV_CD_M,
        TRIM(TRANSLATE(div.div_desc, chr(10)||chr(11)||chr(13), ' ')) AS DIV_NAME,
        TRIM(TRANSLATE(merchant_hier_line_cd, chr(10)||chr(11)||chr(13), ' ')) AS LINE_CD_M,
        TRIM(TRANSLATE(line.line_desc, chr(10)||chr(11)||chr(13), ' ')) AS LINE_NAME,
        TRIM(TRANSLATE(merchant_hier_dept_cd, chr(10)||chr(11)||chr(13), ' ')) AS DEPT_CD_M,
        TRIM(TRANSLATE(dept.dept_desc, chr(10)||chr(11)||chr(13), ' ')) AS DEPT_NAME,
        TRIM(TRANSLATE(merchant_hier_class_cd, chr(10)||chr(11)||chr(13), ' ')) AS CLASS_CD_M,
        TRIM(TRANSLATE(class.class_desc, chr(10)||chr(11)||chr(13), ' ')) AS CLASS_NAME,
        TRIM(TRANSLATE(merchant_hier_cat_cd, chr(10)||chr(11)||chr(13), ' ')) AS CAT_CD_M,
        TRIM(TRANSLATE(cat.cat_desc, chr(10)||chr(11)||chr(13), ' ')) AS CAT_NAME,
        STYLE || ' ' || DESCRIPTION || ' ' || DIV_CD_M || ' ' || DIV_NAME || ' ' || LINE_CD_M || ' ' || LINE_NAME || ' ' || DEPT_CD_M || ' ' || DEPT_NAME || ' ' || CLASS_CD_M || ' ' || CLASS_NAME || ' ' || CAT_CD_M || ' ' || CAT_NAME AS FULL_FETCH
    FROM  mw_product_raw p,
        mw_mh_division_raw div,
        mw_mh_department_raw dept,
        mw_mh_productline_raw line,
        mw_mh_class_raw class,
        mw_mh_category_raw cat
    WHERE  p.merchant_hier_div_cd = div.div_cd and
        p.merchant_hier_line_cd = line.line_cd and
        p.merchant_hier_dept_cd = dept.dept_cd and
        p.merchant_hier_class_cd = class.class_cd and
        p.merchant_hier_cat_cd = cat.cat_cd
),

stg_style_hierarchy_mw AS (
    SELECT 
        STYLE,
        DIV_CD_M,
        DIV_NAME,
        LINE_CD_M,
        LINE_NAME,
        DEPT_CD_M,
        DEPT_NAME,
        CLASS_CD_M,
        CLASS_NAME,
        CAT_CD_M,
        CAT_NAME,
        DESCRIPTION,
        CASE
            WHEN CONTAINS(FULL_FETCH,'SHOE') OR CONTAINS(FULL_FETCH,'FOOT') THEN 'Apparel & Accessories > Shoes'
            WHEN CONTAINS(FULL_FETCH,'JEWEL') THEN 'Apparel & Accessories > Jewelry'
            WHEN CONTAINS(FULL_FETCH,'BAG') AND CONTAINS(FULL_FETCH,'CASE') THEN 'Apparel & Accessories > Handbags, Wallets & Cases'
            WHEN CONTAINS(FULL_FETCH,'BAG') THEN 'Apparel & Accessories > Handbag & Wallet Accessories'
            WHEN CONTAINS(FULL_FETCH,'OUTER') THEN 'Apparel & Accessories > Clothing > Outerwear'
            WHEN CONTAINS(FULL_FETCH,'ACTIVE') THEN 'Apparel & Accessories > Clothing > Activewear'
            WHEN CONTAINS(LINE_NAME,'BABY') THEN 'Apparel & Accessories > Clothing > Baby & Toddler Clothing'
            WHEN CONTAINS(FULL_FETCH,'DRESS') THEN 'Apparel & Accessories > Clothing > Dresses'
            WHEN CONTAINS(FULL_FETCH,'SWIM') AND CONTAINS(FULL_FETCH,'ONE P') THEN 'Apparel & Accessories > Clothing > One-Pieces'
            WHEN CONTAINS(FULL_FETCH,'SWIM') THEN 'Apparel & Accessories > Clothing > Swimwear'
            WHEN CONTAINS(FULL_FETCH,'PANT') THEN 'Apparel & Accessories > Clothing > Pants'
            WHEN CONTAINS(FULL_FETCH,'SHIRT') OR CONTAINS(FULL_FETCH,'TOP') OR CONTAINS(CLASS_NAME,'TEE') THEN 'Apparel & Accessories > Clothing > Shirts & Tops'
            WHEN CONTAINS(FULL_FETCH,'SHORT') THEN 'Apparel & Accessories > Clothing > Shorts'
            WHEN CONTAINS(FULL_FETCH,'SKIRT') THEN 'Apparel & Accessories > Clothing > Skirts'
            WHEN CONTAINS(FULL_FETCH,'SLEEP') OR CONTAINS(FULL_FETCH,'LOUNGE') THEN 'Apparel & Accessories > Clothing > Sleepwear & Loungewear'
            WHEN CONTAINS(FULL_FETCH,'SUIT') THEN 'Apparel & Accessories > Clothing > Suits'
            WHEN CONTAINS(FULL_FETCH,'UNDERW') OR CONTAINS(FULL_FETCH,'SOCK') THEN 'Apparel & Accessories > Clothing > Underwear & Socks'
            WHEN CONTAINS(FULL_FETCH,'WEDDING') THEN 'Apparel & Accessories > Clothing > Wedding & Bridal Party Dresses'
            WHEN CONTAINS(FULL_FETCH,'ACC') THEN 'Apparel & Accessories > Clothing Accessories'
            ELSE 'Apparel & Accessories > Clothing'
        END CATEGORY
    FROM stg_style_hierarchy_mw_raw
)

SELECT * FROM stg_style_hierarchy_mw