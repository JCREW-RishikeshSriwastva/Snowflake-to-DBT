WITH
mw_talkoot_attributes AS (
    SELECT
        PRD_ID AS STYLE,
        CASE
            WHEN mw_sustainability_details IS NOT NULL THEN REPLACE(REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE (TRIM (NVL(mw_sustainability_details,'')),'\t', ' '), '<[^>]*>', ''),'<.*?>', ''),'<', ''),'>', '')
            ELSE mw_sustainability_details
        END AS mw_sustainability_details,
        CASE
            WHEN mw_fit_details IS NOT NULL THEN REPLACE(REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE (TRIM (NVL(mw_fit_details,'')),'\t', ' '), '<[^>]*>', ''),'<.*?>', ''),'<', ''),'>', '') 
            ELSE mw_fit_details
        END AS mw_fit_details,
        CASE
            WHEN mw_material_and_care_details IS NULL AND mw_material_and_care_and_product_details IS NULL THEN NULL
            ELSE REPLACE(REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE (TRIM (NVL(mw_material_and_care_and_product_details,'')||NVL(mw_material_and_care_details,'')),'\t', ' '), '<[^>]*>', ''),'<.*?>', ''),'<', ''),'>', '') 
        END AS mw_material_and_care_details
    FROM 
        (SELECT
            PRD_ID,
            {{html_entity_decode('PRD_ATR_VAL')}} AS PRD_ATR_VAL,
            LOWER(PRD_ATTRIBUTE) AS PRD_ATTRIBUTE
        FROM {{ ref('stg_mif__mw_product_attribute') }}
        WHERE LOWER(PRD_ATTRIBUTE) in ('mw_sustainability_details','mw_fit_details','mw_material_and_care_details','mw_material_and_care_and_product_details')
        AND LENGTH(PRD_ID)=5
        )
    PIVOT (MAX(PRD_ATR_VAL) for PRD_ATTRIBUTE in ('mw_sustainability_details' AS mw_sustainability_details,
                                                  'mw_fit_details' AS mw_fit_details, 
                                                  'mw_material_and_care_details' AS mw_material_and_care_details,
                                                  'mw_material_and_care_and_product_details' AS mw_material_and_care_and_product_details)) AS P
)

SELECT * FROM mw_talkoot_attributes