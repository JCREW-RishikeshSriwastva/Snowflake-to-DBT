{{
    config(
        materialized='table',
        unique_key='ExternalId',
        pre_hook='{{ create_remove_special_chars_function() }}'                    
    )
}}

WITH
int_sfcc_product AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        SHORT_DESCRIPTION,
        DESCRIPTION,
        CONCAT(REGEXP_REPLACE(REPLACE(link, '''', ''), '/p.*$', ''),'/p/',ITEM_GROUP_ID) AS MODIFIED_LINK,
        FAMILY_ID,
        DEFAULT_COLOR_CODE,
        ROW_NUMBER() OVER (PARTITION BY ITEM_GROUP_ID ORDER BY ITEM_GROUP_ID) AS ROW_NUM
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE NVL(LINK,'') LIKE '%www.madewell.com%'
    AND ID NOT IN ('99101566093','99101776410') -- Excluded GCs
),

int_style_attrib AS (
    SELECT
        ITEM_GROUP_ID AS STYLE,
        MAX(PRICE) AS MAX_PRICE,
        MIN(SALE_PRICE) AS MIN_SALE_PRICE
    FROM {{ ref('mkt_mw_product_base_en') }}
    WHERE NVL(LINK,'') LIKE '%www.madewell.com%'
    GROUP BY ITEM_GROUP_ID
),

int_mw_style_inv AS (
    SELECT
        STYLE,
        ON_HAND_QTY+ON_ORDER_QTY AS QTY
    FROM {{ ref('int_mif__mw_style_inv') }}
),

int_mw_dropship_inv AS (
    SELECT
        STYLE,
        LISTAGG(GTIN,'|') AS STYLE_GTINS
    FROM (
            SELECT
                SUBSTRING(VARIANT,0,5) AS STYLE,
                GTIN
            FROM {{ ref('int_mif__mw_dropship_inv') }}
        )
    GROUP BY STYLE
),

int_mw_product_hierarchy AS (
    SELECT
        STYLE,
        REGEXP_REPLACE(DEPT_NAME, '/', '-') AS DEPT_NAME
    FROM {{ ref('int_mif__mw_product_hierarchy') }}
),

int_mw_sku_attributes AS (
    SELECT
        STYLE,
        LISTAGG(LPAD(CAST(SKU AS STRING), 13, '0'),'|') AS EANS,
    FROM {{ ref('int_mif__mw_sku_attributes') }}
    WHERE SKU_STATUS='A' AND NVL(SKU,'')!=''
    GROUP BY STYLE
),

mkt_mw_bluecore_product AS (
    SELECT
        CASE
            WHEN NVL(TRIM(A.STYLE),'')!='' THEN '<ExternalId>' || A.STYLE || '</ExternalId>' 
            ELSE null
        END AS ExternalId,
        {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.remove_special_chars(SHORT_DESCRIPTION) AS SHORT_DESCRIPTION_MOD,
        {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}
            {% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE
            {% else %} {{ target.database }}.{{ target.schema }}
            {% endif %}.remove_special_chars(DESCRIPTION) AS DESCRIPTION_MOD,
        '<Name>' || SHORT_DESCRIPTION_MOD || '</Name>' AS Name,
        '<Description>' || DESCRIPTION_MOD || '</Description>' AS Description,
        '<BrandExternalId>MW</BrandExternalId>' AS BrandExternalId,
        '<CategoryExternalId>' || DEPT_NAME || '</CategoryExternalId>' AS CategoryExternalId,
        '<ProductPageUrl>' || MODIFIED_LINK || '</ProductPageUrl>' AS ProductPageUrl,
        REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(ProductPageUrl, 'www\.madewell\.com', 'qa.madewell.com'),'-' || A.style, '/' || A.style),'\.html', '') AS qa_ProductPageUrl,
        CASE
            WHEN NVL(DEFAULT_COLOR_CODE,'')!='' THEN '<ImageUrl>https://www.madewell.com/images/' || A.STYLE || '_' || DEFAULT_COLOR_CODE || '?\$pdp_fs418\$</ImageUrl>'
            ELSE '<ImageUrl/>'
        END AS IMAGE_URL,        
        '<Attribute id="highestPrice"><Value>' || MAX_PRICE || '</Value></Attribute>' AS Attribute_highestPrice,
        '<Attribute id="lowestPrice"><Value>' || MIN_SALE_PRICE || '</Value></Attribute>' AS Attribute_lowestPrice,
        CASE
            WHEN NVL(MAX_PRICE,0)=NVL(MIN_SALE_PRICE,0) THEN '<Attribute id="fullPriceProduct"><Value>' || true || '</Value></Attribute>'
            ELSE '<Attribute id="fullPriceProduct"><Value>' || false || '</Value></Attribute>'
        END AS Attribute_fullPriceProduct,
        '<Attribute id="inventory"><Value>' || QTY || '</Value></Attribute>'AS Attribute_inventory,
        '<Attribute id="department"><Value>' || DEPT_NAME || '</Value></Attribute>' AS Atribute_department,
        CASE
            WHEN NVL(FAMILY_ID,'')!='' THEN '<Attribute id="BV_FE_FAMILY"><Value>' || FAMILY_ID || '</Value></Attribute>'
            ELSE null
        END AS Attribute_BV_FE_FAMILY,
        CASE
            WHEN NVL(FAMILY_ID,'')!='' THEN '<Attribute id="BV_FE_EXPAND"><Value>BV_FE_FAMILY:' || FAMILY_ID || '</Value></Attribute>'
            ELSE null
        END AS Attribute_BV_FE_EXPAND,
        CASE
            WHEN NVL(TRIM(STYLE_GTINS),'')!='' THEN '<UPCs><UPC>' || REPLACE(STYLE_GTINS,'|','</UPC><UPC>') || '</UPC></UPCs>'
            WHEN NVL(TRIM(EANS),'')!='' THEN '<EANs><EAN>' || REPLACE(EANS,'|','</EAN><EAN>') || '</EAN></EANs>'
            ELSE null
        END AS UPCs_OR_EANs_XML                     
    FROM int_sfcc_product A
    LEFT JOIN int_style_attrib B ON A.STYLE=B.STYLE 
    LEFT JOIN int_mw_dropship_inv C ON A.STYLE=C.STYLE
    INNER JOIN int_mw_product_hierarchy D ON A.STYLE=D.STYLE
    LEFT JOIN int_mw_style_inv E ON A.STYLE=E.STYLE
    LEFT JOIN int_mw_sku_attributes F ON A.STYLE=F.STYLE
    WHERE ROW_NUM=1
)

SELECT * FROM mkt_mw_bluecore_product