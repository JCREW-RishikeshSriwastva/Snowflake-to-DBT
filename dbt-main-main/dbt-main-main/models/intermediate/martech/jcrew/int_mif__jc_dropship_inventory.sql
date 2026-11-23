{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH source_cte as (
    SELECT LEFT(VARIANT,5) AS STYLE
        ,GTIN AS GTIN
        ,'<UPC>' || GTIN || '</UPC>' AS GTIN_AS_UPC

    FROM {{ ref('stg_mif__mw_dropship_inventory') }}
)
SELECT STYLE
        ,LISTAGG(GTIN,'|') WITHIN GROUP (ORDER BY GTIN ASC) AS GTIN
        ,LISTAGG(GTIN_AS_UPC,'') WITHIN GROUP (ORDER BY GTIN ASC) AS GTIN_LIST_AS_UPC
        ,'<UPCs>' || GTIN_LIST_AS_UPC || '</UPCs>' AS GTIN_AS_UPC
FROM source_cte
GROUP BY STYLE