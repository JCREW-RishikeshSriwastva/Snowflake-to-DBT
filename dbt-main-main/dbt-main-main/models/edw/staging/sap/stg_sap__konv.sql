WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','konv_v')) }}
    FROM {{ source('sap', 'konv_v') }}

),

renamed AS (

    SELECT
        --{{ dbt_utils.generate_surrogate_key(['mandt','knumv','kposn','kschl']) }} AS pk, to be added back if needed during downstream build
        knumv AS document_condition_number,
        kposn AS condition_item_number,
        kappl AS application_id,
        kschl AS condition_type,
        cast(kbetr as number(38,2)) as rate,
        waers AS currency,
        knumh AS condition_number,
        lifnr AS vendor_id,
        kunnr AS customer_id,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}

    FROM source

)

SELECT * FROM renamed