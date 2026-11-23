{{ 
    config(
        enabled = false
    ) 
}}
SELECT 
    store_number as "Location Key",
    REPLACE(CAST(calendar_day AS VARCHAR), '-', '')  as "Date Key",
    total_transactions as "Total Transaction",
    email_capture_transactions as "Email Capture Transaction"
FROM {{ ref("cust_transaction") }} 
WHERE 
    calendar_day   = CURRENT_DATE() 