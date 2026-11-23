WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','eket_v')) }}
    FROM {{ source('sap', 'eket_v') }}

),

renamed AS (

    SELECT
        {{dbt_utils.generate_surrogate_key(['ebeln','ebelp','etenr'])}} as pk,
        mandt AS client_id,
        ebeln AS purchase_document_id,
        ebelp AS purchase_line_item_id,
        etenr AS schedule_line_number,
        eindt AS expected_delivery_date,
        menge AS quantity,
        wemng AS quantity_received,
        wamng AS quantity_issued,
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at,

    FROM source

)

SELECT * FROM renamed