WITH 
    source AS (
        SELECT 
            {{ dbt_utils.star(from=source('sap','vbrp_v')) }}
        FROM {{ source('sap', 'vbrp_v') }}
    )

SELECT
    mandt AS client_id,
    vbeln AS billing_document_id,
    posnr AS billing_item_number,
    aubel AS sales_document_id, -- fk: VBAK vbeln
    aupos AS sales_document_item_number, -- fk: VBAP posnr
    matnr AS material_id,
    werks AS store_number,
    fkimg AS quantity,
    vrkme AS sales_uom,
    CAST(wavwr AS NUMBER(36, 2)) AS line_item_base_value,
    netwr AS line_item_net_value,
    ktgrm AS accounting_group,
    sgtxt AS material_description,
    kzwi1 AS subtotal_original_price,
    kzwi2 AS subtotal_retail_price,
    kzwi3 AS subtotal_discount_price_1,
    kzwi4 AS subtotal_discount_price_2,
    {{ general_indicator_flag('shkzg') }} AS is_return,
    NULLIF(SPLIT_PART(sgtxt, '-', 2), '') AS blue_martini_po,
    glchangetime AS last_synced_at,
    {{ is_deleted_flag() }}
FROM source