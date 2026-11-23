{{
    config(
        materialized='table',
        unique_key='ExternalId'
    )
}}

WITH
int_mw_product_hierarchy AS (
    SELECT
        DISTINCT(REGEXP_REPLACE(DEPT_NAME, '/', '-')) AS DEPT_NAME
    FROM {{ ref('int_mif__mw_product_hierarchy') }}
    WHERE NVL(DEPT_NAME,'')!=''
),

mkt_mw_categories AS (
    SELECT
        DEPT_NAME AS ExternalId,
        DEPT_NAME AS Name
    FROM int_mw_product_hierarchy
)

SELECT * FROM mkt_mw_categories