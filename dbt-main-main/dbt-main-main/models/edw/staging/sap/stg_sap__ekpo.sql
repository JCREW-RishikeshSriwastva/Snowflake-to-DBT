WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','ekpo_v')) }}
    FROM {{ source('sap', 'ekpo_v') }}

),

renamed AS (

    SELECT 
        {{ dbt_utils.generate_surrogate_key(['EBELN','EBELP']) }} AS pk,
        mandt AS client_id,
        ebeln AS purchase_document_id,
        ebelp AS purchase_line_item_id,
        NULLIF(uebpo, '00000') AS parent_line_item_id,
        {{general_indicator_flag('loekz', 'L')}} AS delete_flag,
        statu AS document_line_status, --additional
        aedat AS doc_updated_at, --additional
        matnr AS material_id,
        satnr AS style_id,
        bukrs AS company_code,
        werks AS store_number,
        lgort AS storage_location,
        bednr AS tracking_number,
        menge AS quantity, --not converting to integer as source data has use case of decimal quantity per confm from SAP
        meins AS base_uom,
        bpumn AS conversion_denominator,
        --handle empty and invalid netpr (try_cast doesn't work due to different precision/scale among netpr's values)
        CAST(NULLIF(TRIM(netpr), '') as number(38,2)) AS net_price, 
        NULLIF(peinh, 0) AS price_unit,
        CAST(netwr as number(38,2)) AS line_item_net_value,
        {{general_indicator_flag('elikz')}} AS delivery_indicator,
        {{general_indicator_flag('erekz')}} AS final_invoice_indicator,
        knttp AS account_assignment_category,
        {{general_indicator_flag('wepos')}} AS goods_receipt_indicator,
        {{general_indicator_flag('repos')}} AS invoice_receipt_indicator,
        /*
            SAP definition: WEBRE flag(X) is used to identify if invoice verification is done after goods receipt 
            and not on order creation
            Q:Do we use it as goods receipt indicator instead? like whether the line item has been received?
            A:Per rev engg input it's an invoice verification indicator for receieved goods.
        */
        {{general_indicator_flag('webre')}} AS invoice_verified_indicator,
        --ktpnr storage_location, --to check on source for this as ktpnr doesnt seem so per raw data. could be lgort, Saleem to get back
        evers AS shipping_instructions,
        CAST(effwr as number(38,2)) AS effective_value,
        kunnr AS customer_id,
        adrnr AS address_number,
        attyp AS material_category, --Item category for the purchase order item, which defines the role or type of the item
        shpdt AS original_ship_date,
        shpd2 AS revised_ship_date,
        expvz AS item_shipping_method,
        est_eindt AS estimated_goods_receipt_date,
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at

    FROM source

)

SELECT * FROM renamed
