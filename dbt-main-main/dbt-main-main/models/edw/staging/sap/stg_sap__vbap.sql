WITH 
    source AS (
        SELECT 
            {{ dbt_utils.star(from=source('sap','vbap_v')) }}
        FROM {{ source('sap', 'vbap_v') }}
    )

SELECT
    wavwr::NUMBER(36, 2) AS item_net_value,
    kwmeng AS order_quantity,
    kzwi1 AS subtotal_original_price,
    werks AS store_number,
    matnr AS material_id,
    mandt AS client_id,
    vbeln AS sales_document_id,
    posnr AS sales_line_item_number,
    pmatn AS pricing_reference_material_id,
    glchangetime AS last_synced_at,
    {{ is_deleted_flag() }}
FROM source
