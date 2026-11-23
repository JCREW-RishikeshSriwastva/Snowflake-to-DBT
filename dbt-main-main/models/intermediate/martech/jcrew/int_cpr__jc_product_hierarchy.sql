{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
jc_product_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_product') }}
),

jc_mh_division_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_product_division') }}
),

jc_mh_department_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_product_department') }}
),

jc_mh_productline_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_product_line') }}
),

jc_mh_class_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_product_class') }}
),

jc_mh_category_raw AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_product_category') }}
),

stg_style_hierarchy_jc_raw AS (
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
    FROM  jc_product_raw p,
        jc_mh_division_raw div,
        jc_mh_department_raw dept,
        jc_mh_productline_raw line,
        jc_mh_class_raw class,
        jc_mh_category_raw cat
    WHERE  p.merchant_hier_div_cd = div.div_cd and
        p.merchant_hier_line_cd = line.line_cd and
        p.merchant_hier_dept_cd = dept.dept_cd and
        p.merchant_hier_class_cd = class.class_cd and
        p.merchant_hier_cat_cd = cat.cat_cd
),

stg_style_hierarchy_jc AS (
    SELECT 
        STYLE,
        CASE
            WHEN LINE_CD_M='AA1' OR LINE_CD_M='AA2' OR LINE_CD_M='BA1' OR LINE_CD_M='BA2' OR LINE_CD_M='MA2' OR LINE_CD_M='LL0' OR LINE_CD_M='EL0' THEN 'male'
            WHEN LINE_CD_M='LL3' THEN 'unisex'
            ELSE 'female'
        END GENDER,
        CASE 
            WHEN LINE_CD_M='LL1' OR LINE_CD_M='EL1' OR LINE_CD_M='LL0' OR LINE_CD_M='EL0' THEN 'kids'
            WHEN LINE_CD_M='LL3' THEN 'infant'
            ELSE 'adult'
        END AGE,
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
        END CATEGORY,
        CASE
            WHEN DIV_CD_M IN ('B','C','D','E') THEN 'FA'
            WHEN STARTSWITH(DIV_NAME,'MW') THEN 'MW'
            ELSE 'JC'
        END BRAND,
        DESCRIPTION,
        DIV_NAME,
        DIV_CD_M,
        LINE_NAME,
        LINE_CD_M,
        DEPT_NAME,
        DEPT_CD_M,
        CLASS_NAME,
        CLASS_CD_M,
        CAT_NAME,
        CAT_CD_M,
        CASE
            WHEN AGE='infant' THEN 'Babys'
            WHEN AGE='kids' AND GENDER='male' THEN 'Boys'
            WHEN AGE='kids' AND GENDER='female' THEN 'Girls'
            WHEN AGE='adult' AND GENDER='male' THEN 'Men'
            WHEN AGE='adult' AND GENDER='female' THEN 'Women'
        END AS GENDER2,
    FROM stg_style_hierarchy_jc_raw
)

SELECT * FROM stg_style_hierarchy_jc