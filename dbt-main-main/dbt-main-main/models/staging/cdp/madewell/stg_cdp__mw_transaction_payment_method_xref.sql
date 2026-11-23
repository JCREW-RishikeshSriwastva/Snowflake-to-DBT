{{
    config(
        materialized='view',
        unique_key='transaction_payment_method_id'
    )
}}
WITH
transaction_payment_xref_raw AS (
    SELECT * FROM {{source('src_cdp_raw','payment_xref_mw')}}
    WHERE sourcepaymentmethodnumber IS NOT NULL
    
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourcepaymentmethodnumber, sourcetransactionnumber
                ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
)

SELECT
    p.sourcepaymentmethodnumber AS payment_method_id,
    p.sourcetransactionnumber AS transaction_id,
    p.sourcetransactionnumberalt AS transaction_id_alt,
    p.salerevenue AS sales_revenue,
    p.salerevenueoriginalcurrency AS sales_revenue_original_currency,
    p.currency,
    p.cardnumberhash AS card_number_hash,
    p.cardholdername AS card_holder_name,
    p.paymentstatus AS payment_status,
    p.ingested_datetime AS last_updated_datetime,
    p.sourcepaymentmethodnumber || '_'
    || p.sourcetransactionnumber || '_' || '1' AS transaction_payment_method_id
FROM
    transaction_payment_xref_raw AS p