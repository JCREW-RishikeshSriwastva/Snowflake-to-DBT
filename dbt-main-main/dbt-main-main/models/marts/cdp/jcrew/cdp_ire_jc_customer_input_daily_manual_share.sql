{{
    config(
        materialized='view',
        tags=['transunion','cdp']
    )
}}


WITH 
lookback_definition AS (
    SELECT value FROM {{ source('src_cdp_ire', 'jc_configuration') }}
    WHERE type = 'LOOKBACK_DAYS'
),
base_customer AS (
    SELECT 
        'JCFA' AS brand,
        * 
    FROM 
        {{ ref('int_cdp__ire_jc_customer_input') }}
    WHERE 
        last_updated_datetime::DATE >= DATEADD(DAY, (SELECT value FROM lookback_definition), SYSDATE()::DATE)
    QUALIFY ROW_NUMBER() OVER (PARTITION BY crm_record_id ORDER BY first_name, middle_name, last_name, phone1, phone2, phone3, email, street_address_1, street_address_2, city, state, zip_code, zip_code_extension DESC) = 1
)

SELECT i.*
FROM 
    base_customer i 