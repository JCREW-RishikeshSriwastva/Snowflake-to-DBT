{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH
jc_intl_countries_sorted AS (
    SELECT
        BRAND,
        LISTAGG(value, ',') WITHIN GROUP (ORDER BY value) AS COUNTRIES
    FROM {{ ref('ref_mkt_intl_countries') }},
        LATERAL FLATTEN(input => SPLIT(COUNTRIES, ',')) AS f
    WHERE BRAND='jc'
    GROUP BY BRAND
),

jc_intl_countries AS (
    -- Split ref_mkt_intl_countries into individual countries
    SELECT DISTINCT TRIM(value) AS COUNTRY
    FROM jc_intl_countries_sorted,
        LATERAL FLATTEN(input => SPLIT(countries, ','))
),

stg_jc_style_attributes_sorted AS (
    SELECT 
        STYLE,
        LISTAGG(value, ',') WITHIN GROUP (ORDER BY value) AS SHIP_RESTRICTED,
        'jc' AS TEMP_BRAND
    FROM {{ ref('stg_cpr__jc_style_attributes') }},
        LATERAL FLATTEN(input => SPLIT(SHIP_RESTRICTED, ',')) AS f
    WHERE LENGTH(STYLE)=5
    AND SHIP_RESTRICTED IS NOT NULL
    GROUP BY STYLE
),

stg_jc_style_attributes AS (
    -- Split stg_cpr__jc_style_attributes into individual countries per style
    SELECT 
        STYLE, 
        TRIM(value) AS SHIP_RESTRICTED
    FROM stg_jc_style_attributes_sorted,
         LATERAL FLATTEN(input => SPLIT(SHIP_RESTRICTED, ','))
    WHERE LENGTH(STYLE)=5
    AND SHIP_RESTRICTED IS NOT NULL
),

jc_excluded_intl_countries AS (
    SELECT
        STYLE,
        LISTAGG(SHIP_RESTRICTED, ',') WITHIN GROUP (ORDER BY SHIP_RESTRICTED) AS EXCLUDED_COUNTRIES
    FROM stg_jc_style_attributes B
    JOIN jc_intl_countries A ON B.SHIP_RESTRICTED=A.COUNTRY
    GROUP BY STYLE
),

jc_allowed_intl_countries_all_combinations AS (
    -- Create all combinations of style x allowed country
    SELECT STYLE, COUNTRY
    FROM (SELECT DISTINCT STYLE FROM stg_jc_style_attributes) B
    CROSS JOIN jc_intl_countries A
),

jc_allowed_intl_countries_missing AS (
    -- Find which countries from ref_mkt_intl_countries are NOT in stg_cpr__jc_style_attributes for each style
    SELECT A.STYLE, A.COUNTRY
    FROM jc_allowed_intl_countries_all_combinations A
    LEFT JOIN stg_jc_style_attributes B
      ON A.STYLE = B.STYLE AND A.COUNTRY = B.SHIP_RESTRICTED
    WHERE b.SHIP_RESTRICTED IS NULL
),

jc_allowed_intl_countries AS (
    SELECT
        STYLE,
        LISTAGG(COUNTRY, ',') WITHIN GROUP (ORDER BY COUNTRY) AS ALLOWED_COUNTRIES
    FROM jc_allowed_intl_countries_missing
    GROUP BY STYLE    
),

jc_style_intl_countries AS (
    SELECT
        A.STYLE,
        B.EXCLUDED_COUNTRIES,
        C.ALLOWED_COUNTRIES,
        CASE 
            WHEN NVL(B.EXCLUDED_COUNTRIES,'')!='' AND B.EXCLUDED_COUNTRIES=D.COUNTRIES THEN 'Y'
            WHEN NVL(B.EXCLUDED_COUNTRIES,'')!='' AND ((ARRAY_SIZE(SPLIT(B.EXCLUDED_COUNTRIES,','))/ARRAY_SIZE(SPLIT(D.COUNTRIES,',')))*100)>90 THEN 'Y'
            ELSE 'N'
        END AS EXCLUDED_ALL_COUNTRIES
    FROM stg_jc_style_attributes_sorted A 
    LEFT JOIN jc_excluded_intl_countries B ON A.STYLE = B.STYLE
    LEFT JOIN jc_allowed_intl_countries C ON A.STYLE = C.STYLE 
    LEFT JOIN jc_intl_countries_sorted D ON A.TEMP_BRAND=D.BRAND
)

SELECT * FROM jc_style_intl_countries