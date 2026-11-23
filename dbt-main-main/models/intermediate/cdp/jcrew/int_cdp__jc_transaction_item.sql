{{
    config(
        materialized='table',
        unique_key='transaction_item_id'
    )
}}
WITH
transaction_header AS (
    SELECT * FROM {{ ref('int_cdp__jc_transaction_header_cust_match') }}
),

transaction_item AS (
    SELECT * FROM {{ ref('stg_cdp__jc_transaction_item') }}
)

SELECT
    {{ int_transaction_item_field_list() }}
FROM
    transaction_item AS it
LEFT JOIN
    transaction_header AS hd
    ON it.transaction_id = hd.transaction_id