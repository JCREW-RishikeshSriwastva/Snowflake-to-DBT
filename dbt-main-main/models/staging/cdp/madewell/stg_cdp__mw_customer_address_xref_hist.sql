{{
    config(
        materialized='view',
        unique_key='customer_address_xref_id',
        tags=['transunion','cdp','cdp_customer']
    )
}}

WITH
customer_address_xref_raw AS (
    SELECT * FROM {{ source('src_cdp_raw','customeraddressxref_mw_cdp') }}
    WHERE NOT (sourcecustomernumber IS NULL AND sourceaddressnumber IS NULL)
    QUALIFY
        ROW_NUMBER()
            OVER (
                PARTITION BY sourcecustomernumber, sourceaddressnumber
                ORDER BY file_name DESC NULLS LAST, ingested_datetime DESC NULLS LAST
            )
        = 1
),


prekey AS (
    SELECT
        sourceaddressnumber AS address_id,
        sourcecustomernumber AS customer_id,
        ingested_datetime AS last_updated_datetime
    FROM
        customer_address_xref_raw
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['address_id','customer_id']) }} AS customer_address_xref_id,
    *
FROM
    prekey
