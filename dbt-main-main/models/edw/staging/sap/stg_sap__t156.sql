WITH source AS (
    SELECT * FROM {{ source('sap', 't156_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'bwart']) }} AS pk,
        mandt AS client_id,
        bwart AS movement_type,
        shkzg AS debit_credit_indicator,
        {{ general_indicator_flag('xstbw') }} AS is_reversal_movement_type,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
