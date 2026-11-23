{{
    config(
        materialized='view',
        unique_key='source_address_id',
        tags=['cdp_customer','cdp']
    )
}}

    /*
        Getting raw data from source and adding a surrogate key that uniquely identifies each group of address fields
        We're doing this because sourceaddressnumber in itself is not a true identifier of a unique record 
        and is not uniform as identified in DA-2393. Hence this surrogate key will be used later for dedup purpose.
    */

WITH address_raw AS(
    SELECT 
    *,
        {{ dbt_utils.generate_surrogate_key
        (['UPPER(sourceaddressnumber)', 'UPPER(address1)', 'UPPER(address2)', 'UPPER(city)', 'zip', 'zipext',
          'UPPER(state)', 'UPPER(countrycode)', 'UPPER(addresstype)', 'UPPER(storeflag)'])}}
    AS source_address_id
    FROM {{ source('src_cdp_raw','address_jc_cdp') }}
    WHERE sourceaddressnumber IS NOT NULL
),

    /*
        Eliminating duplicate records ONLY if the same group of fields are found again in the source
        with different file name or ingested date.

    */

address_deduped AS (
    SELECT *
    FROM address_raw
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY source_address_id
                ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
),

-- Attaching address_source too in our surrogate key and replacing the previous key since it has already served our dedup purpose
address_sap AS (
    SELECT
        'SAP BW' AS address_source,
        {{ dbt_utils.generate_surrogate_key (['source_address_id','address_source'])}} as source_address_id,
        address1 AS street_address_1,
        address2 AS street_address_2,
        city,
        zip AS zip_code,
        zipext AS zip_code_extension,
        state,
        countrycode AS country,
        countrycode AS country_code,
        addresstype AS address_type,
        storeflag AS store_flag,
        ingested_datetime AS last_updated_datetime,
        sourceaddressnumber AS address_id
    FROM address_deduped
)

SELECT
    source_address_id,
    address_source,
    address_id,
    street_address_1,
    street_address_2,
    city,
    state,
    zip_code,
    zip_code_extension,
    country,
    country_code,
    address_type,
    store_flag,
    last_updated_datetime
FROM
    address_sap




/* for basic unit test queries refer: DA-2393*/