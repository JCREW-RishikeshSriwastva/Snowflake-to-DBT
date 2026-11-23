WITH source AS (
    SELECT * FROM {{ source('sap', 'eine_v') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'infnr', 'ekorg']) }} AS pk,
        mandt as client_id,
        infnr AS agreement_record_id,
        ekorg as purchasing_org,
        TRY_CAST(TRIM(netpr) AS NUMBER) AS net_price,
        peinh as price_unit,
        bprme as price_uom,
        waers as currency,
        prdat as valid_to,
        {{general_indicator_flag('loekz') }} as deletion_indicator,
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at
    FROM source
)

SELECT * FROM renamed
