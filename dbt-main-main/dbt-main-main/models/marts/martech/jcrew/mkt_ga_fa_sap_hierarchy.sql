{{
    config(
        materialized='table'
    )
}}

WITH int_ga_fa_sap_hierarchy AS (
    SELECT *
    FROM {{ ref('int_ga_fa_sap_hierarchy') }}
),

int_style_family AS (
    SELECT *
    FROM {{ ref('int_sfcc__fa_style_family') }}
),

int_family_sap_hierarchy AS (
    SELECT
        B.FAMILY_ID AS ga_productSku,
        ga_dimension71,
        ga_dimension34,
        ga_dimension35,
        ga_dimension36,
        ga_dimension37,
        ga_dimension38,
        ga_productBrand,
        ga_dimension85,
        ga_dimension86,
        ga_dimension96,
        ga_dimension97,
        ga_dimension98
    FROM int_ga_fa_sap_hierarchy A
    INNER JOIN int_style_family B
    ON A.ga_productSku=B.PRODUCT_ID
),

mkt_ga_fa_sap_hierarchy AS (
    SELECT *
    FROM int_family_sap_hierarchy
    UNION
    SELECT *
    FROM int_ga_fa_sap_hierarchy
)

select * from mkt_ga_fa_sap_hierarchy