{{
    config(
        materialized='table',
        pre_hook='{{ create_remove_special_chars_function() }}'
    )
}}

WITH int_product_hierarchy_cte as (
    SELECT STYLE
            , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.remove_special_chars(DEPT_NAME) AS STYLE_HIER_DEPT                                          --> hash_style_hier_dept
            , CASE WHEN DEPT_NAME = 'M SHORTS' OR DEPT_NAME = 'M PANTS' THEN 1 ELSE null END AS MENS_SHORTS_PANTS   --> hash_mens_pants_shorts
            , replace(STYLE_HIER_DEPT, '/', '-') AS DEPT                                                            --> dept
            , '<Attribute id=\"department\"><Value>' || STYLE_HIER_DEPT || '</Value></Attribute>' AS DEPT_NAME_XML
            , '<CategoryExternalId>' || STYLE_HIER_DEPT || '</CategoryExternalId>' AS CAT_EXT_ID_XML
            , CAT_CD_M                                                                                              --> cat_cd - hash_style_hier
            , {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.remove_special_chars(CAT_NAME) AS CAT_NAME_M                                                --> cat_name - hash_cat_desc
            , '<Category><ExternalId>' || DEPT || '</ExternalId><Name>' || DEPT || '</Name></Category>' AS CATEGORY_EXT_ID_DEPT_XML            --> hash_dept_desc

    FROM {{ ref('int_cpr__jc_product_hierarchy') }}

)
SELECT  iph1.*
FROM int_product_hierarchy_cte iph1

