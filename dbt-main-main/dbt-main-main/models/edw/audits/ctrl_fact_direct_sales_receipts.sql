{{
    config(
        materialized='view',
        tags=['control']
    )
}}

{#
    Control report: legacy T_PAYMENT_ALL vs fact_direct_sales_receipts.

    Old = EDW.ANALYTICS.T_PAYMENT_ALL with Alpha padding stripped (ctrl-only)
          so keys align with unpadded MAO PKs in the mart. Split-tender legs
          (several rows per transaction) are summed to the transaction, so a
          dropped leg in the mart surfaces as a processed_amount mismatch.
    New = fact_direct_sales_receipts (MAO + legacy backfill), with brand_id F
          mapped to J (ctrl-only) because BW tagged Factory as J.
    card_type: old-side ZCCDBRAND codes mapped to MAO names (ctrl-only).

    PK = payment_transaction_key
        = hash(payment_transaction_pk, brand_id)

    Window: last 30 days of payment_date on BOTH sides.
    Scope (BOTH sides): orders that have a settlement (BIL) at any date, per the
          mart. BW never loads orders that never settled (abandoned / declined
          authorizations). Rows with unknown order_pk are kept.
    summarize=true → overlap counts; empty/single full-match row = success.
#}

{% set old_fact_direct_sales_receipts %}

    WITH settled_orders AS (

        -- BW loads an order's transactions only once the order has a settlement (BIL);
        -- orders that never settled (abandoned / declined auths) never reach T_PAYMENT_ALL
        SELECT DISTINCT order_pk
        FROM {{ ref('fact_direct_sales_receipts') }}
        WHERE payment_state_code = 'BIL'
          AND order_pk IS NOT NULL

    ),

    legacy AS (

        SELECT
            NULLIF(LTRIM(zpay_id::VARCHAR, '0'), '') AS payment_transaction_pk,
            NULLIF(TRIM(zsourcedb::VARCHAR), '') AS brand_id,
            NULLIF(LTRIM(zorh_id::VARCHAR, '0'), '') AS order_pk,
            -- ctrl-only: BW ZCCDBRAND is CHAR 6 (MASTERCARD→MASTER, DISCOVER→DISCOV);
            -- PPL / AFTERP / KLAR are NULL card_type in MAO (pending consumer sign-off)
            CASE
                WHEN TRIM(zccdbrand::VARCHAR) IN ('PPL', 'AFTERP', 'KLAR') THEN NULL
                WHEN TRIM(zccdbrand::VARCHAR) = 'MASTER' THEN 'MASTERCARD'
                WHEN TRIM(zccdbrand::VARCHAR) = 'DISCOV' THEN 'DISCOVER'
                ELSE NULLIF(TRIM(zccdbrand::VARCHAR), '')
            END AS card_type,
            NULLIF(TRIM(zpy_grp::VARCHAR), '') AS payment_group,
            NULLIF(TRIM(zstate_cd::VARCHAR), '') AS payment_state_code,
            NULLIF(TRIM(zcct_cd::VARCHAR), '') AS payment_close_result_code,
            TRY_TO_NUMBER(amount::VARCHAR, 18, 2) AS processed_amount,
            COALESCE(
                TRY_TO_DATE(zpay_dt::VARCHAR, 'YYYYMMDD'),
                TRY_TO_DATE(zpay_dt::VARCHAR)
            ) AS payment_date,
            COALESCE(NULLIF(TRIM(currency::VARCHAR), ''), 'USD') AS currency_code,
            update_ts AS updated_at
        FROM {{ source('edw', 't_payment_all') }}

    ),

    -- split-tender rows summed to the transaction (true total to check the mart against)
    deduped AS (

        SELECT
            * EXCLUDE (processed_amount),
            SUM(processed_amount) OVER (
                PARTITION BY payment_transaction_pk, brand_id
            ) AS processed_amount
        FROM legacy
        WHERE payment_transaction_pk IS NOT NULL
          AND payment_date >= DATEADD('day', -30, CURRENT_DATE())
          AND (order_pk IS NULL OR order_pk IN (SELECT order_pk FROM settled_orders))
        QUALIFY ROW_NUMBER() OVER (
            PARTITION BY payment_transaction_pk, brand_id
            ORDER BY updated_at DESC NULLS LAST
        ) = 1

    )

    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'payment_transaction_pk',
            'brand_id'
        ]) }} AS payment_transaction_key,
        payment_transaction_pk,
        brand_id,
        order_pk,
        card_type,
        payment_group,
        payment_state_code,
        payment_close_result_code,
        processed_amount,
        payment_date,
        currency_code
    FROM deduped

{% endset %}

{% set new_fact_direct_sales_receipts %}

    WITH settled_orders AS (

        -- BW loads an order's transactions only once the order has a settlement (BIL);
        -- orders that never settled (abandoned / declined auths) never reach T_PAYMENT_ALL
        SELECT DISTINCT order_pk
        FROM {{ ref('fact_direct_sales_receipts') }}
        WHERE payment_state_code = 'BIL'
          AND order_pk IS NOT NULL

    ),

    fact AS (

        SELECT
            payment_transaction_pk,
            IFF(brand_id = 'F', 'J', brand_id) AS brand_id,
            order_pk,
            card_type,
            payment_group,
            payment_state_code,
            payment_close_result_code,
            processed_amount,
            payment_date,
            currency_code
        FROM {{ ref('fact_direct_sales_receipts') }}
        WHERE payment_date >= DATEADD('day', -30, CURRENT_DATE())
          AND (order_pk IS NULL OR order_pk IN (SELECT order_pk FROM settled_orders))

    )

    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'payment_transaction_pk',
            'brand_id'
        ]) }} AS payment_transaction_key,
        payment_transaction_pk,
        brand_id,
        order_pk,
        card_type,
        payment_group,
        payment_state_code,
        payment_close_result_code,
        processed_amount,
        payment_date,
        currency_code
    FROM fact

{% endset %}

{{
    audit_helper.compare_queries(
        a_query=old_fact_direct_sales_receipts,
        b_query=new_fact_direct_sales_receipts,
        primary_key='payment_transaction_key',
        summarize=true
    )
}}
