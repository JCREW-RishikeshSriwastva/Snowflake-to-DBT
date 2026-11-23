WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','ekpa_v')) }}
    FROM {{ source('sap', 'ekpa_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['EBELN','EBELP','PARVW','PARZA']) }} AS pk,
        ebeln AS purchase_document_id,
        ebelp AS purchase_line_item_id,
        parvw AS partner_function,
        parza AS partner_line_number,
        lifn2 AS secondary_vendor_id,        
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at,

    FROM source

)

SELECT * FROM renamed
