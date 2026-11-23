{{
    config(
        materialized='view',
        unique_key='transaction_item_message_id'
    )
}}
WITH
transaction_item_message_xref_raw AS (
    SELECT * FROM {{source('src_cdp_raw','transactionpromoxref_mw')}}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY sourcemessagenumber ORDER BY ingested_datetime DESC) = 1
)

SELECT
    x.sourcemessagenumber AS message_id,
    x.sourcetransactionitemnumber AS transaction_item_id,
    'PROMOTION' AS transaction_item_message_type,
    x.ingested_datetime AS last_updated_datetime,
    x.sourcemessagenumber || '_' || x.sourcetransactionitemnumber AS transaction_item_message_id
FROM
    transaction_item_message_xref_raw AS x