{{
    config(
        materialized='view',
        unique_key='source_customer_id',
        tags=['cdp_customer','cdp']
    )
}}

WITH
dnm_alm_dnr AS (
    SELECT * FROM {{ source('src_cdp_raw','dnm_alm_dnr_jc') }}
)

SELECT 
    sourcecustomernumber AS customer_id,
    * EXCLUDE (sourcecustomernumber, ingested_datetime, file_name),
    ingested_datetime AS last_updated_datetime
FROM 
    dnm_alm_dnr