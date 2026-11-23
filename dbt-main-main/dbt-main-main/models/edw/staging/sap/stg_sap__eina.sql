WITH source AS (
    SELECT * FROM {{ source('sap', 'eina_v') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'infnr']) }} AS pk,
        mandt as client_id,
        infnr AS agreement_record_id,
        lifnr as vendor_id,
        matnr as material_id,
        matkl as material_group_code,
        {{general_indicator_flag('loekz') }} as deletion_indicator,
         {{ is_deleted_flag() }},
        glchangetime AS last_synced_at
    FROM source
)

SELECT * FROM renamed
