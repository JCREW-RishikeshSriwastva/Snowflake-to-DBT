WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','ekbe_v')) }}
    FROM {{ source('sap', 'ekbe_v') }}

),

renamed AS (

    SELECT
        ebeln AS purchase_document_id,
        ebelp AS purchase_line_item_id,
        vgabe AS purchase_event_type,
        bwart AS movement_type,
        menge AS quantity,
        dmbtr AS amount_local_currency,
        hswae AS local_currency,
        waers AS currency,
        budat AS document_posting_date,
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at,

    FROM source

)

SELECT * FROM renamed
