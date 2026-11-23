WITH source AS (
    SELECT * FROM {{ source('sap', 'lfa1_v') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'lifnr']) }} AS pk,
        mandt as client_id,
        lifnr as vendor_id,
        name1 as vendor_name,
        ktokk as vendor_type_code,
        adrnr as address_number,
        {{ general_indicator_flag('sperr') }} as is_vendor_blocked,
        {{ general_indicator_flag('loevm') }} as deletion_indicator,
        erdat as created_at,
        glchangetime as last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed
