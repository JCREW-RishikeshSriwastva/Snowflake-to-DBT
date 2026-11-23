{{
    config(
        materialized='table',
        unique_key='STYLE',
        pre_hook='{{ clean_category_function() }}'
    )
}}

WITH
int_jc_canonical_cat_temp1 AS (
    SELECT
        STYLE,
        --REPLACE(REPLACE(REPLACE(REPLACE(REFINED_CATEGORY_ID,'categories',''),'||','|'),'|','~'),'-and-',' ') AS REFINED_CATEGORY_ID,
        {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
        {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
        {% else %} {{ target.database }}.{{ target.schema }}
        {% endif %}.get_cat(REFINED_CATEGORY_ID)  AS REFINED_CATEGORY_ID,
        ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY REFINED_CATEGORY_ID) AS ROW_NUM
        FROM {{ ref('int_cpr__jc_canonical_cat_style') }}
),

first_category AS (
    SELECT 
        STYLE, 
        REFINED_CATEGORY_ID AS FIRST_REFINED_CATEGORY_ID
    FROM int_jc_canonical_cat_temp1
    WHERE ROW_NUM = 1
),

other_categories AS (
    SELECT 
        STYLE, 
        LISTAGG(REFINED_CATEGORY_ID, ',') AS REMAINING_REFINED_CATEGORY_ID
    FROM int_jc_canonical_cat_temp1
    WHERE ROW_NUM > 1
    GROUP BY STYLE
),

combined_categories_temp AS (
    SELECT 
        f.STYLE,
        CONCAT(FIRST_REFINED_CATEGORY_ID,
            CASE 
                WHEN r.REMAINING_REFINED_CATEGORY_ID IS NOT NULL THEN CONCAT(',', r.REMAINING_REFINED_CATEGORY_ID)
                ELSE ''
            END
        ) AS CONCATENATED_REFINED_CATEGORY_ID
    FROM first_category f
    LEFT JOIN other_categories r ON f.STYLE = r.STYLE
),

int_all_category AS (
    SELECT * FROM (SELECT
        REPLACE(REPLACE(CATEGORY_ID,'-','_'),'|','~') AS CAT_ID,
        LEFT(PRODUCT_ID,5) AS STYLE,
        FILE,
        ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY CAT_ID) AS ROW_NUM
    FROM {{ ref('int_sfcc__all_category_export') }}
    WHERE FILE='JCREW'
    AND PRODUCT_ID LIKE '%-%'
    AND CATEGORY_ID NOT LIKE '%mixed|%'
    AND CATEGORY_ID LIKE '%sale%')
    WHERE ROW_NUM=1
),

all_combined_categories AS (
    SELECT
        A.STYLE,
        CASE
            WHEN NVL(B.CAT_ID,'')!='' THEN REPLACE(A.CONCATENATED_REFINED_CATEGORY_ID,'-',' ') || ',' || B.CAT_ID 
            ELSE REPLACE(A.CONCATENATED_REFINED_CATEGORY_ID,'-',' ') 
        END AS REFINED_COMBINED_CANONICAL_CATEGORY_ID
    FROM combined_categories_temp A 
    LEFT JOIN int_all_category B ON A.STYLE=B.STYLE
)

SELECT * FROM all_combined_categories