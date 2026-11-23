WITH source AS (
    SELECT * FROM {{ source('sap', 'mkpf_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'mblnr', 'mjahr']) }} AS pk,
        mandt as client_id,
        mblnr as material_document_id,
        TRY_CAST(mjahr AS INTEGER) as material_document_year,
        budat as document_posting_date,
        bldat as document_date,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
