WITH source AS (
    SELECT 
        {{ dbt_utils.star(from=source('sap','vbkd_v')) }}
    FROM {{ source('sap', 'vbkd_v') }}
),

renamed AS (

    SELECT
        mandt AS client_id,
        vbeln AS sales_document_id,
        posnr AS sales_line_item_number,
        fkdat AS billing_date,
        bstkd_e AS ship_to_order_number,
        bstkd AS sold_to_order_number,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed