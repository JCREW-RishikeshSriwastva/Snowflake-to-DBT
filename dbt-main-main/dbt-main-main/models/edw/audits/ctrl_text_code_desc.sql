/*
    Control Report: Text Code Dictionaries

    Purpose: Compare legacy EDW.ANALYTICS.T_TEXT_CODE_DESC (unified TABLENAME + TEXT_CODE
    lookup) with the nine replacement dim_* tables stacked to the same grain.

    Primary key: dictionary_name + text_code
      dictionary_name maps BW-style T_TEXT_CODE_DESC.TABLENAME values onto the
      target dim_* (TCOUNTRY → dim_country, TRT_SEASON → dim_season, etc.).

    Compared attribute: UPPER(TRIM(text_description)). Codes should match; BW vs SAP
    text may still differ in punctuation or wording.

    Excluded from comparison:
      - updated_at / UPDATE_TS: load-time on the new models, BW extract time on legacy
      - TABLENAME raw values: replaced by dictionary_name
      - unmapped TABLENAME slices: filtered out of the legacy query

    To get detailed rows that are not aligned, take the Snowflake query generated
    from this model and replace: select * from final
          with: select * from all_records where in_a = false or in_b = false order by 1
*/

{% set old_text_code_desc %}

WITH mapped AS (

    SELECT
        CASE UPPER(TRIM(tablename))
            WHEN 'TCOUNTRY' THEN 'dim_country'
            WHEN 'TRT_SEASON' THEN 'dim_season'
            WHEN 'TINCOTERMS' THEN 'dim_incoterm'
            WHEN 'TZC_FRGKE' THEN 'dim_release_indicator'
            WHEN 'T16FB' THEN 'dim_release_indicator'
            WHEN 'T16FE' THEN 'dim_release_indicator'
            WHEN 'T16FH' THEN 'dim_release_indicator'
            WHEN 'TPUR_GROUP' THEN 'dim_purchasing_group'
            WHEN 'TZEXPVZ' THEN 'dim_mode_of_transport'
            WHEN 'TDOCTYPE' THEN 'dim_purchasing_document_type'
            WHEN 'TZPOEVERS' THEN 'dim_shipping_instruction'
            WHEN 'TFACTORY' THEN 'dim_factory'
            -- Unmapped TABLENAME values are dropped below; they are not one of the nine dictionaries.
            ELSE NULL
        END AS dictionary_name,
        TRIM(text_code) AS text_code,
        UPPER(TRIM(text_description)) AS text_description
    FROM {{ ref('stg_edw__t_text_code_desc') }}

)

SELECT
    dictionary_name,
    text_code,
    text_description
FROM mapped
WHERE dictionary_name IS NOT NULL

{% endset %}

{% set new_text_code_desc %}

SELECT
    'dim_country' AS dictionary_name,
    TRIM(country_code) AS text_code,
    UPPER(TRIM(country_description)) AS text_description
FROM {{ ref('dim_country') }}

UNION ALL

SELECT
    'dim_season' AS dictionary_name,
    TRIM(season_code) AS text_code,
    UPPER(TRIM(season_description)) AS text_description
FROM {{ ref('dim_season') }}

UNION ALL

SELECT
    'dim_incoterm' AS dictionary_name,
    TRIM(incoterms) AS text_code,
    UPPER(TRIM(incoterm_description)) AS text_description
FROM {{ ref('dim_incoterm') }}

UNION ALL

SELECT
    'dim_release_indicator' AS dictionary_name,
    TRIM(release_indicator) AS text_code,
    UPPER(TRIM(release_indicator_description)) AS text_description
FROM {{ ref('dim_release_indicator') }}

UNION ALL

SELECT
    'dim_purchasing_group' AS dictionary_name,
    TRIM(purchasing_group) AS text_code,
    UPPER(TRIM(purchasing_group_description)) AS text_description
FROM {{ ref('dim_purchasing_group') }}

UNION ALL

SELECT
    'dim_mode_of_transport' AS dictionary_name,
    TRIM(item_shipping_method) AS text_code,
    UPPER(TRIM(mode_of_transport_description)) AS text_description
FROM {{ ref('dim_mode_of_transport') }}

UNION ALL

SELECT
    'dim_purchasing_document_type' AS dictionary_name,
    TRIM(purchasing_document_type_code) AS text_code,
    UPPER(TRIM(purchasing_document_type_description)) AS text_description
FROM {{ ref('dim_purchasing_document_type') }}

UNION ALL

SELECT
    'dim_shipping_instruction' AS dictionary_name,
    TRIM(shipping_instructions) AS text_code,
    UPPER(TRIM(shipping_instruction_description)) AS text_description
FROM {{ ref('dim_shipping_instruction') }}

UNION ALL

SELECT
    'dim_factory' AS dictionary_name,
    TRIM(factory_id) AS text_code,
    UPPER(TRIM(factory_name)) AS text_description
FROM {{ ref('dim_factory') }}

{% endset %}

{{
    audit_helper.compare_queries(
        a_query     = old_text_code_desc,
        b_query     = new_text_code_desc,
        primary_key = ['dictionary_name', 'text_code'],
        summarize   = true
    )
}}
