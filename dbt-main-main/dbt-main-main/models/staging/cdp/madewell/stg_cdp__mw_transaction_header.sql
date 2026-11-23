{{
    config(
        materialized='view',
        unique_key='transaction_id'
    )
}}
WITH
transaction_header AS (
    SELECT * FROM {{ source('src_cdp_raw','transactionheader_mw') }}
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourcetransactionnumber
                ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
)

SELECT
    {{ stg_transaction_header_field_list() }}
FROM
    transaction_header