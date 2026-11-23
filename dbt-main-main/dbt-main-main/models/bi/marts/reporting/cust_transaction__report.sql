{{ 
    config(
        enabled = false
    )
}}

SELECT 
    store_number as "Location Key",
    REPLACE(CAST(calendar_day AS VARCHAR), '-', '') as "Date Key",
    total_transactions as "Total Transaction",
    email_capture_transactions as "Email Capture Transaction"
From {{ ref("cust_transaction") }} 
WHERE 
    calendar_day   = DATEADD('day', -1, CURRENT_DATE())