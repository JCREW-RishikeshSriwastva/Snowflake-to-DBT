{{
    config(
        materialized='table',
        unique_key='SKU'
    )
}}

WITH
stg_sku_displayOn AS (
    SELECT *
    FROM {{ ref('stg_cpr__jc_sku_displayon') }}
),

int_sku_displayOn_raw AS (
    SELECT
        EAN_UPC AS SKU,
        CASE
            WHEN NVL(SALE_US,'')='false' THEN 'standard_usd'
            ELSE
                CASE
                    WHEN NVL(SSIFUS,'')='true' THEN
                        CASE
                            WHEN NVL(HSISUS,'')='true' THEN 'standard_usd'
                            ELSE 'standard_usd,sale_usd'
                        END
                END
        END AS VAL1,
        'search_usd' AS VAL2,
        CASE
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_CA,'')='false' THEN 'standard_cad'
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_CA,'')!='false' THEN 
                CASE
                    WHEN NVL(SSIFCA,'')='true' THEN
                        CASE 
                            WHEN NVL(HSISCA,'')='true' THEN 'standard_cad'
                            ELSE 'standard_cad,sale_cad'
                        END
                END
        END AS VAL3,
        CASE
            WHEN NVL(BRAND,'')='JC' THEN 'search_cad'
        END AS VAL4,
        CASE
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_GB,'')='false' THEN 'standard_gbp'
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_GB,'')!='false' THEN 
                CASE
                    WHEN NVL(SSIFGB,'')='true' THEN
                        CASE 
                            WHEN NVL(HSISGB,'')='true' THEN 'standard_gbp'
                            ELSE 'standard_gbp,sale_gbp'
                        END
                END
        END AS VAL5,
        CASE
            WHEN NVL(BRAND,'')='JC' THEN 'search_gbp'
        END AS VAL6,
        CASE
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_HK,'')='false' THEN 'standard_hkd'
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_HK,'')!='false' THEN 
                CASE
                    WHEN NVL(SSIFHK,'')='true' THEN
                        CASE 
                            WHEN NVL(HSISGB,'')='true' THEN 'standard_hkd'
                            ELSE 'standard_hkd,sale_hkd'
                        END
                END
        END AS VAL7,
        CASE
            WHEN NVL(BRAND,'')='JC' THEN 'search_hkd'
        END AS VAL8,
        CASE
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_EU,'')='false' THEN 'standard_eur'
            WHEN NVL(BRAND,'')='JC' AND NVL(SALE_EU,'')!='false' THEN 
                CASE
                    WHEN NVL(SSIFEU,'')='true' THEN
                        CASE 
                            WHEN NVL(HSISEU,'')='true' THEN 'standard_eur'
                            ELSE 'standard_eur,sale_eur'
                        END
                END
        END AS VAL9,
        CASE
            WHEN NVL(BRAND,'')='JC' THEN 'search_eur'
        END AS VAL10,
        CASE
            WHEN NVL(SALE_IT,'')='false' THEN 'standard_intl'
            ELSE
                CASE
                    WHEN NVL(SSIFIT,'')='true' THEN
                        CASE
                            WHEN NVL(HSISIT,'')='true' THEN 'standard_intl'
                            ELSE 'standard_intl,sale_intl'
                        END
                END
        END AS VAL11,
        'search_intl' AS VAL12
    FROM stg_sku_displayOn
),

int_sku_displayOn AS (
    SELECT
        SKU,
        ARRAY_TO_STRING(
           FILTER(ARRAY_CONSTRUCT(VAL1,VAL2,VAL3,VAL4,VAL5,VAL6,VAL7,VAL8,VAL9,VAL10,VAL11,VAL12),
            x -> x IS NOT NULL AND x <> ''), ','
       ) AS DISPLAYON
    FROM int_sku_displayOn_raw
)

SELECT * FROM int_sku_displayOn