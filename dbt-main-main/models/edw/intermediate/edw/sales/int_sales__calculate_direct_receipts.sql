{{
    config(
        materialized='ephemeral'
    )
}}

{#
    Direct (MAO / OMS) payment transactions decoded to T_PAYMENT_ALL codes.
    Replicates BW ADSO /BIC/ZADSO_19A2 logic.

    Grain: 1 row per (payment_transaction_pk, brand_id).
      BW also had ZCCD_ID in the key, but it is always NULL for MAO — omitted.

    PCI: exclude request_token, account numbers, card expiry, name_on_card, billing name.
    No post-join QUALIFY on transactions — payment_transaction_pk is unique in staging.
#}

WITH pay_txn AS (

    SELECT
        payment_transaction_pk,
        payment_method_pk,
        order_id,
        processed_amount,
        transaction_type,
        payment_response_status,
        status,
        transaction_date,
        created_at,
        updated_at
    FROM {{ ref('stg_mao__pay_payment_transaction') }}
    WHERE COALESCE(_fivetran_deleted, FALSE) = FALSE

),

pay_method AS (

    SELECT
        payment_method_pk,
        payment_header_pk,
        card_type,
        payment_type,
        ext_alternate_payment_type,
        currency_code
    FROM {{ ref('stg_mao__pay_payment_method') }}
    WHERE COALESCE(_fivetran_deleted, FALSE) = FALSE

),

pay_header AS (

    SELECT
        payment_header_pk,
        order_id
    FROM {{ ref('stg_mao__pay_payment_header') }}
    WHERE COALESCE(_fivetran_deleted, FALSE) = FALSE

),

-- payment_header has order_id (business id), not order_pk — take latest order per id
ord_order AS (

    SELECT
        order_pk,
        order_id,
        brand_id
    FROM {{ ref('stg_mao__ord_order') }}
    WHERE COALESCE(_fivetran_deleted, FALSE) = FALSE
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY order_id
        ORDER BY updated_at DESC NULLS LAST, created_at DESC NULLS LAST
    ) = 1

),

final AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'txn.payment_transaction_pk',
            'ord.brand_id'
        ]) }} AS payment_transaction_key,
        txn.payment_transaction_pk,
        ord.brand_id,
        ord.order_pk,
        COALESCE(hdr.order_id, txn.order_id) AS order_id,
        method.payment_method_pk,
        hdr.payment_header_pk,

        UPPER(method.card_type) AS card_type,
        method.payment_type,
        CASE
            WHEN method.ext_alternate_payment_type = 'ApplePay' THEN 'APPLEPAY'
            ELSE UPPER(REPLACE(method.payment_type, ' ', ''))
        END AS payment_group,

        CASE
            WHEN txn.transaction_type = 'Settlement'
                AND txn.payment_response_status = 'Failure' THEN 'INV'
            WHEN txn.transaction_type = 'Settlement'
                AND txn.payment_response_status = 'Success' THEN 'BIL'
            WHEN txn.transaction_type = 'Authorization Reversal'
                AND txn.payment_response_status = 'Success' THEN 'CAN'
            WHEN txn.transaction_type = 'Authorization'
                AND txn.payment_response_status = 'Success' THEN 'AUT'
            WHEN txn.transaction_type = 'Refund'
                AND txn.payment_response_status = 'Success' THEN 'CRD'
            ELSE NULL
        END AS payment_state_code,

        CASE
            WHEN txn.status = 'Closed'
                AND txn.payment_response_status = 'Success' THEN 'S'
            WHEN txn.status = 'Closed'
                AND txn.payment_response_status = 'Failure' THEN 'F'
            ELSE NULL
        END AS payment_close_result_code,

        txn.transaction_type,
        txn.payment_response_status,
        txn.status,
        CAST(txn.processed_amount AS NUMBER(18, 2)) AS processed_amount,
        DATE(CONVERT_TIMEZONE('America/New_York', txn.transaction_date)) AS payment_date,
        DATE(txn.created_at) AS create_date,
        COALESCE(NULLIF(TRIM(method.currency_code), ''), 'USD') AS currency_code,
        txn.updated_at
    FROM pay_txn AS txn
    INNER JOIN pay_method AS method
        ON txn.payment_method_pk = method.payment_method_pk
    LEFT JOIN pay_header AS hdr
        ON method.payment_header_pk = hdr.payment_header_pk
    LEFT JOIN ord_order AS ord
        ON COALESCE(hdr.order_id, txn.order_id) = ord.order_id

)

SELECT * FROM final
