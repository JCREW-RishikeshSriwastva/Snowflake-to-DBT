{{
    config(
        materialized='view',
        unique_key='store_id'
    )
}}
WITH
organization_raw_latest AS (
    SELECT 
        * EXCLUDE (totalsellingsqft,storemalltype,status,storeclosedate),
        LAST_VALUE(totalsellingsqft IGNORE NULLS) OVER (PARTITION BY sourceorganizationnumber ORDER BY file_name DESC NULLS LAST) AS total_selling_sqft,
        LAST_VALUE(storemalltype IGNORE NULLS) OVER (PARTITION BY sourceorganizationnumber ORDER BY file_name DESC NULLS LAST) AS store_mall_type,
        LAST_VALUE(status IGNORE NULLS) OVER (PARTITION BY sourceorganizationnumber ORDER BY file_name DESC NULLS LAST) AS status,
        LAST_VALUE(storeclosedate IGNORE NULLS) OVER (PARTITION BY sourceorganizationnumber ORDER BY file_name DESC NULLS LAST) AS storeclosedate  
    FROM 
        {{ source('src_cdp_raw','organization_jc') }}
    WHERE 
        sourceorganizationnumber NOT IN ('FA','JC')
    QUALIFY ROW_NUMBER() OVER ( PARTITION BY sourceorganizationnumber ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST) = 1
)

SELECT
    sourceorganizationnumber AS store_id,
    name,
    parentsourceorganizationnumber AS parent_store_id,
    brand,
    address1 AS street_address,
    TRIM(city, ' ') AS city,
    zip,
    storeregion AS store_region,
    storedistrict AS store_district,
    totalsqft AS total_sqft,
    total_selling_sqft,
    store_mall_type,
    ingested_datetime AS last_updated_datetime,
    UPPER(COALESCE(country, 'US')) AS country,
    UPPER(COALESCE(type, 'OTHER')) AS store_type,
    UPPER(state) AS state,
    status,
    --CAST(latitude AS NUMBER) AS latitude,
    --CAST(longitude AS NUMBER) AS longitude,
    TO_DATE(storeopendate, 'YYYYMMDD') AS store_open_date,
    TO_DATE(storeclosedate, 'YYYYMMDD') AS store_close_date
FROM
    organization_raw_latest 