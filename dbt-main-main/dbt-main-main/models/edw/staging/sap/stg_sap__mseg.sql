WITH source AS (
    SELECT * FROM {{ source('sap', 'mseg_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mblnr', 'mandt', 'mjahr', 'zeile']) }} AS pk,
        mandt AS client_id,
        mblnr AS material_document_id,
        TRY_CAST(mjahr AS INTEGER) AS material_document_year,
        zeile AS material_line_item_id,
        budat_mkpf AS document_posting_date,
        TRY_CAST(SUBSTR(budat_mkpf, 1, 4) AS INTEGER) AS document_posting_year,
        matnr AS material_id,
        bukrs AS company_code,
        lgort AS storage_location,
        meins AS base_uom,
        menge AS quantity,
        waers AS currency,
        werks AS store_number,
        ummat AS issuing_material_id,
        kzbew AS movement_indicator,
        bwart AS movement_type,
        umwrk AS issuing_store_number,
        lifnr AS vendor_id,
        llief AS supplying_vendor_id,
        kunnr AS customer_id,
        shkzg AS debit_credit_indicator,
        kzbws AS stock_indicator,
        sobkz AS special_stock_indicator,
        grund AS movement_reason,
        dmbtr AS amount_in_local_currency,
        bnbtr AS delivery_costs_in_local_currency,
        vkwra AS value_at_sales_prices_excluding_vat,
        vkwrt AS value_at_sales_prices_including_vat,
        gsber AS business_area,
        kokrs AS controlling_area,
        kostl AS cost_center,
        prctr AS profit_center,
        ebeln AS purchase_document_id,
        ebelp AS purchase_line_item_id,
        kdauf AS sales_order_id,
        kdpos AS sales_line_item_id,
        aufnr AS order_id,
        sakto AS gl_account_id,
        bustm AS posting_string_for_quantities,
        xauto AS item_automatically_created,
        CASE
            WHEN zustd_t156m = 'F' THEN ''  -- 'Unrestricted-use stock' code is empty string in Stock Type lookup
            ELSE zustd_t156m
        END AS stock_type_modification,
        TRY_CAST(CONCAT(cpudt_mkpf, ' ', cputm_mkpf) AS TIMESTAMP_NTZ) AS created_at,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
        --CHARG as batch_number, -- all are null value
        --BWTAR as valuation_type, -- all are null value
        --INSMK as stock_type, -- doesn't include 'In Transit' so not used
        --KDEIN as delivery_schedule, -- We have only '0000'
        --LGPLA as storage_id, -- all are null value
        --LGNUM as warehouse_number, -- all are null value
        --LGTYP as storage_type, -- all are null value
        --KSTRG as cost_object, -- commented because all null value
        --AUFPL as route_number, -- Having all value as '0000000000'
        --PS_PSP_PNR as wbs_element_id, -- we have only '00000000' in all rows
        --AKTNR as promotion, -- all are null value
        --BWVORG
    FROM source
)

SELECT * FROM renamed_columns
