{{
    config(
        materialized='table',
        unique_key='STYLE',
        pre_hook='{{ create_slugify_function() }}'
    )
}}

WITH
int_jc_categories_id AS (
    SELECT 
        PRODUCT_ID, 
        CATEGORY_ID, 
        CASE
            WHEN NVL(CATEGORY_ID,'')!='' AND REGEXP_INSTR(CATEGORY_ID,'\\>',1,5) > 0 THEN REPLACE(SUBSTR(CATEGORY_ID,1,REGEXP_INSTR(CATEGORY_ID,'\\>',1,5)-1),'>','/') 
            WHEN NVL(CATEGORY_ID,'')!='' AND REGEXP_INSTR(CATEGORY_ID,'\\>',1,5) = 0 THEN REPLACE(CATEGORY_ID,'>','/')
            ELSE ''
        END AS REFIND_CATEGORY_ID
    FROM {{ ref('int_cpr__jc_category_id') }}
),

int_fa_categories_id AS (
    SELECT 
        PRODUCT_ID, 
        CATEGORY_ID,
        CASE
            WHEN NVL(CATEGORY_ID,'')!='' AND REGEXP_INSTR(CATEGORY_ID,'\\>',1,5) > 0 THEN REPLACE(SUBSTR(CATEGORY_ID,1,REGEXP_INSTR(CATEGORY_ID,'\\>',1,5)-1),'>','/')
            WHEN NVL(CATEGORY_ID,'')!='' AND REGEXP_INSTR(CATEGORY_ID,'\\>',1,5) = 0 THEN REPLACE(CATEGORY_ID,'>','/')
            ELSE ''
        END AS REFIND_CATEGORY_ID
    FROM {{ ref('int_cpr__fa_category_id') }}
),

int_categories_id AS (
    SELECT *
    FROM int_jc_categories_id
    UNION 
    SELECT *
    FROM int_fa_categories_id
    WHERE PRODUCT_ID NOT IN (
        SELECT PRODUCT_ID
        FROM int_jc_categories_id
    )
),

stg_style_attributes AS (
    SELECT
        STYLE,
        {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
        {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
        {% else %} {{ target.database }}.{{ target.schema }}
        {% endif %}.slugify(REPLACE(SHORT_DESCRIPTION,'&amp;','')) AS SLUGIFY_SHORT_DESC
    FROM {{ ref('stg_cpr__jc_style_attributes') }}
    WHERE LENGTH(STYLE)=5
),

int_style_lable_jc AS (
    SELECT * FROM {{ ref('int_cpr__jc_style') }}
),

int_jc_pdp_link AS (
    SELECT
        A.STYLE,
        CASE 
            WHEN C.PRODUCT_ID IS NOT NULL AND C.REFIND_CATEGORY_ID!='' AND NVL(TRIM(B.LABEL),'')!='' AND NVL(TRIM(E.SLUGIFY_SHORT_DESC),'')!='' THEN '/p/' || C.REFIND_CATEGORY_ID || '/' || REPLACE(REPLACE(LOWER(TRIM(B.LABEL)),' ','-'),'''','') || '-' || TRIM(E.SLUGIFY_SHORT_DESC) || '/' || C.PRODUCT_ID
            WHEN C.PRODUCT_ID IS NOT NULL AND C.REFIND_CATEGORY_ID!='' AND NVL(TRIM(E.SLUGIFY_SHORT_DESC),'')!='' THEN '/p/' || C.REFIND_CATEGORY_ID || '/' || TRIM(E.SLUGIFY_SHORT_DESC) || '/' || C.PRODUCT_ID
            WHEN D.PRODUCT_ID IS NOT NULL AND D.REFIND_CATEGORY_ID!='' AND NVL(TRIM(A.SLUGIFY_SHORT_DESC),'')!='' THEN '/p/' || D.REFIND_CATEGORY_ID || '/' || TRIM(A.SLUGIFY_SHORT_DESC) || '/' || D.PRODUCT_ID
            ELSE ''
        END AS PDP_LINK,
        CASE 
            WHEN C.PRODUCT_ID IS NOT NULL AND C.REFIND_CATEGORY_ID!='' THEN C.REFIND_CATEGORY_ID
            WHEN D.PRODUCT_ID IS NOT NULL AND D.REFIND_CATEGORY_ID!='' THEN D.REFIND_CATEGORY_ID
            ELSE NULL
        END AS PDP_CATEGORY
    FROM stg_style_attributes A
    LEFT JOIN int_style_lable_jc B ON A.STYLE=B.EXT
    LEFT JOIN int_categories_id C ON B.BASE=C.PRODUCT_ID
    LEFT JOIN int_categories_id D ON A.STYLE=D.PRODUCT_ID 
    LEFT JOIN stg_style_attributes E ON B.BASE=E.STYLE
)

SELECT * FROM int_jc_pdp_link