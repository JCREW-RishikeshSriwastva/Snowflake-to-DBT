{{
    config(
        materialized='view'
    )
}}

SELECT 
    *,
    SYSDATE() last_updated_datetime
FROM 
    {{ ref('cdp_payment_methods') }}