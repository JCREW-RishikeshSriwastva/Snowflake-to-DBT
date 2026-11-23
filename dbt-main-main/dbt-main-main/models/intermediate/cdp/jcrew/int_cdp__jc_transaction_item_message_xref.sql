{{
    config(
        materialized='table',
        unique_key='transaction_item_message_id'
    )
}}
WITH
transaction_item_message_xref_raw AS (
    SELECT * FROM {{ ref('stg_cdp__jc_transaction_item_message_xref') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY message_id ORDER BY last_updated_datetime DESC) = 1
),

transaction_item_detail AS (
    SELECT DISTINCT
        transaction_item_id,
        transaction_id
    FROM
        {{ ref('int_cdp__jc_transaction_item') }}
)

SELECT
    x.*,
    d.transaction_id
FROM
    transaction_item_message_xref_raw AS x
LEFT JOIN
    transaction_item_detail AS d
    ON x.transaction_item_id = d.transaction_item_id

