{{
    config(
        materialized='view',
        unique_key='transaction_item_id'
    )
}}
WITH
transaction_item AS (
    SELECT * FROM {{ source('src_cdp_raw','transactionitem_jc') }}
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourcetransactionnumber, sourcetransactionitemnumber
                ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
)

SELECT
    {{ stg_transaction_item_field_list() }}
FROM
    transaction_item AS it