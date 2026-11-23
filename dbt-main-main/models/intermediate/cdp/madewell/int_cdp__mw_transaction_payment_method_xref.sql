{{
    config(
        materialized='table',
        unique_key='transaction_payment_method_id'
    )
}}
WITH
transaction_payment_xref AS (
    SELECT * FROM {{ ref('stg_cdp__mw_transaction_payment_method_xref') }}
),

transaction_datetime AS (
    SELECT DISTINCT
        transaction_id,
        transaction_date
    FROM 
        {{ ref('int_cdp__mw_transaction_item') }}
)

SELECT
    p.*,
    t.transaction_date
FROM
    transaction_payment_xref AS p
INNER JOIN
    transaction_datetime AS t
    ON p.transaction_id = t.transaction_id