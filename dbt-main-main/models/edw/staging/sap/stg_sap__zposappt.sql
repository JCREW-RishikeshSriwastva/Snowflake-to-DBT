WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 'jcrew_zposappt')) }}
    FROM {{ source('sap', 'jcrew_zposappt') }}

),

renamed AS (

    SELECT
        mandt               AS client_id,
        store               AS store_number,
        tran_date           AS transaction_date,
        register            AS pos_register_number,
        tran_num            AS pos_transaction_number,
        tran_time           AS transaction_time,
        {{ general_indicator_flag('client_tran', 'Y') }} AS is_client_transaction,
        {{ general_indicator_flag('appt_tran', 'Y') }} AS is_appointment_transaction,
        {{ general_indicator_flag('event_tran', 'Y') }} AS is_event_transaction,
        glchangetime        AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
