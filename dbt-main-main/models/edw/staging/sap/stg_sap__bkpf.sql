{{
    config(
        enabled=False
    )
}}
WITH

source AS (

    SELECT * FROM {{ source('sap', 'bkpf_v') }}

),

renamed_columns AS (

    SELECT
        belnr AS accounting_document_id,
        hwaer AS local_currency
    FROM source

)

SELECT * FROM renamed_columns
