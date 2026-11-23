WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 's120_v')) }}
    FROM {{ source('sap', 's120_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['werks', 'sptag', 'bonnr', 'kasnr', 'kschl', 'condnr', 'matnr', 'kvorg']) }} AS pk,
        mandt                               AS client_id,
        sptag                               AS posting_date,
        werks                               AS store_number,
        kasnr                               AS pos_register_number,
        bonnr                               AS receipt_number,
        matnr                               AS material_id,
        eannr                               AS eanupc,
        kschl                               AS condition_type,
        kvorg                               AS transaction_type_code,
        condnr                              AS condition_sequence_number,
        spmon                               AS posting_period,
        spwoc                               AS posting_week,
        spbup                               AS posting_fiscal_period,
        vrkme                               AS sales_uom,
        basme                               AS base_uom,
        waerk                               AS document_currency,
        TRY_CAST(vkmng::VARCHAR AS INTEGER)               AS sales_quantity,
        TRY_CAST(umsmng::VARCHAR AS INTEGER)              AS sales_base_quantity,
        TRY_CAST(umsgvp::VARCHAR AS NUMBER(18,2))         AS net_sales_excluding_tax,
        TRY_CAST(umsgvo::VARCHAR AS NUMBER(18,2))         AS net_sales_including_tax,
        TRY_CAST(umsgeo_01::VARCHAR AS NUMBER(18,2))      AS sales_cost_amount,
        TRY_CAST(prsnls::VARCHAR AS NUMBER(18,2))         AS price_reduction_amount,
        TRY_CAST(pdiff::VARCHAR AS NUMBER(18,2))          AS price_difference_amount,
        TRY_CAST(azbon::VARCHAR AS INTEGER)               AS transaction_count,
        TRY_CAST(bonpos::VARCHAR AS INTEGER)              AS receipt_item_count,
        aktnr                               AS promotion,
        matkl                               AS material_group,
        vkstd                               AS sales_hour,
        zmttl                               AS payment_method_code,
        kunnr                               AS customer_id,
        ccins                               AS card_type,
        ccnum                               AS card_number,
        kkenn                               AS receipt_condition_type,
        ezeit                               AS transaction_time,
        TRY_CAST(zmums::VARCHAR AS NUMBER(18,2))          AS tender_amount,
        sernr                               AS serial_number,
        NULLIF(kundk, '')                    AS customer_classification_code,
        TRY_CAST(anzcond::VARCHAR AS INTEGER)             AS condition_count,
        vkfnr                               AS sales_associate_number,
        TRY_CAST(prvbt::VARCHAR AS NUMBER(18,2))          AS commission_amount,
        umart                               AS transaction_category,
        vkorg                               AS sales_organization,
        vtweg                               AS distribution_channel,
        kbdnr                               AS cashier_number,
        condid                              AS condition_id,
        paydir                              AS payment_direction,
        TRY_CAST(umsgvc::VARCHAR AS NUMBER(18,2))         AS sales_amount_local,
        NULLIF(TRIM(bbynr), '')              AS store_promo_code,
        glchangetime                        AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
