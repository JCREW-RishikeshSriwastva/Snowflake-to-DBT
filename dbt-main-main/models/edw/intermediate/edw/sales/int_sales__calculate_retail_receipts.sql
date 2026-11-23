{{
    config(
        materialized='ephemeral'
    )
}}

{#
    T_SALES_PAYMENT reconstruction from ECC source tables.
    Replicates SAP BW InfoCube Z_C07_15 logic.

    Source: SAP_ECC.PRD.S120_V (POS Communication)
    Lookups: MARA_V (season), /JCREW/ZPOSAPPT (appointment flags)

    BW transformation chain:
      2LIS_44_POSREC extractor → multiple intermediate cubes → Z_C07_15
    Collapsed into a single intermediate model in dbt.

    IMPORTANT: S120 already stores amounts with correct sign (negatives for
    returns/cancellations via UMART='B'). No sign-flipping is needed.
    See Blueprint "Transformation Logic" section.

    Currency: Measures are stored in document currency only. USD conversion is
    owned by the BI semantic layer. document_currency is included as an ingredient.
#}

-- Source CTEs: select and clean columns from each source table

WITH source_s120 AS (

    SELECT
        s.posting_date,
        s.store_number,
        LPAD(TRIM(s.pos_register_number), 10, '0')                     AS pos_register_number,
        LPAD(TRIM(s.receipt_number), 15, '0')                           AS receipt_number,
        s.material_id,
        s.eanupc,
        s.condition_type,
        s.transaction_type_code,
        s.condition_sequence_number,
        s.distribution_channel,
        s.sales_organization,
        s.document_currency,
        s.sales_quantity,
        s.sales_base_quantity,
        s.net_sales_excluding_tax,
        s.net_sales_including_tax,
        s.sales_cost_amount,
        s.tender_amount,
        s.commission_amount,
        s.price_reduction_amount,
        s.price_difference_amount,
        s.transaction_count,
        s.receipt_item_count,
        s.condition_count,
        REPLACE(s.transaction_time::VARCHAR, ':', '')                    AS transaction_time,
        LEFT(s.transaction_time::VARCHAR, 2)                            AS sale_hour,
        LPAD(TRIM(s.cashier_number), 10, '0')                          AS cashier_number,
        LPAD(TRIM(s.sales_associate_number), 10, '0')                  AS sales_associate_number,
        s.payment_method_code,
        s.card_type,
        s.card_number                                                    AS card_number_masked,
        s.promotion,
        s.sales_uom,
        s.base_uom,
        s.store_promo_code,
        s.last_synced_at

    FROM {{ ref('stg_sap__s120') }} AS s
    WHERE NOT s.is_deleted

),

source_mara AS (

    SELECT
        material_id,
        season_code,
        season_year
    FROM {{ ref('stg_sap__mara') }}
    WHERE NOT is_deleted

),

source_zposappt AS (

    SELECT
        store_number,
        transaction_date,
        LPAD(pos_register_number, 10, '0')                              AS pos_register_number,
        pos_transaction_number,
        COALESCE(is_client_transaction, FALSE)                          AS is_client_transaction,
        COALESCE(is_appointment_transaction, FALSE)                     AS is_appointment_transaction,
        COALESCE(is_event_transaction, FALSE)                           AS is_event_transaction
    FROM {{ ref('stg_sap__zposappt') }}
    WHERE NOT is_deleted

),

-- Transformation CTEs: joins, derivations, multi-column logic

with_lookups AS (

    SELECT
        s.*,

        -- Season attributes from material master
        m.season_code,
        m.season_year,

        -- Appointment flags from ZPOSAPPT
        appt.is_client_transaction,
        appt.is_appointment_transaction,
        appt.is_event_transaction

    FROM source_s120 AS s

    LEFT JOIN source_mara AS m
        ON s.material_id = m.material_id

    LEFT JOIN source_zposappt AS appt
        ON s.store_number = appt.store_number
        AND s.posting_date = appt.transaction_date
        AND appt.pos_register_number = s.pos_register_number
        AND SUBSTR(s.receipt_number, 10, 6) = appt.pos_transaction_number

),

with_derived AS (

    SELECT
        -- Keys / Grain
        t.store_number,
        t.posting_date,
        t.material_id,
        t.receipt_number,
        t.pos_register_number,
        t.condition_type,
        t.condition_sequence_number,
        t.transaction_type_code,

        -- Time dimensions
        t.transaction_time,
        t.sale_hour,

        -- Dimensions
        t.distribution_channel,
        t.sales_organization,
        t.document_currency,
        t.cashier_number,
        t.sales_associate_number,
        t.payment_method_code,
        t.card_type,
        t.card_number_masked,
        t.promotion,
        t.eanupc,
        t.base_uom,
        t.sales_uom,

        -- Season from MARA lookup
        t.season_code,
        t.season_year,

        -- Appointment flags from ZPOSAPPT
        t.is_client_transaction,
        t.is_appointment_transaction,
        t.is_event_transaction,

        -- Bonus buy coupon number (ZBBYCPNUM derivation from store_promo_code)
        CASE
            WHEN t.store_promo_code IS NOT NULL
                 AND REGEXP_LIKE(TRIM(t.store_promo_code), '^[0-9]+$')
            THEN LPAD(TRIM(t.store_promo_code), 12, '0')
            ELSE NULL
        END                                                             AS bonus_buy_coupon_number,

        -- Measures (in document currency)
        t.net_sales_excluding_tax,
        t.net_sales_including_tax,
        t.sales_cost_amount                                             AS sales_cost,
        t.tender_amount                                                 AS tender,
        t.commission_amount                                             AS commission,
        t.price_reduction_amount                                        AS price_reduction,
        t.price_difference_amount                                       AS price_difference,

        -- Quantities (currency-independent)
        t.sales_base_quantity,
        t.sales_quantity,
        t.condition_count,
        t.receipt_item_count,
        t.transaction_count,

        -- BW-derived field (requires BW team input — see FS issue #1)
        CAST(NULL AS VARCHAR)                                           AS markdown_status,

        -- Incremental tracking
        t.last_synced_at

    FROM with_lookups AS t

)

SELECT * FROM with_derived
