/*
  Legacy EDW.ANALYTICS.T_PAYMENT_ALL staged for historical backfill into
  fact_direct_sales_receipts.

  Maps BW / T_ columns to the mart contract. Strips Alpha zero-padding from
  ZPAY_ID / ZORH_ID so natural keys align with unpadded MAO staging PKs
  (LPAD is legacy-only — not re-applied in the mart).

  Grain: payment_transaction_pk + brand_id
  (= ZPAY_ID + ZSOURCEDB). ZCCD_ID omitted — always NULL for MAO; BM-era
  duplicates on (ZPAY_ID, ZSOURCEDB) keep the latest UPDATE_TS row.
*/

WITH source AS (

    SELECT *
    FROM {{ source('edw', 't_payment_all') }}

),

renamed AS (

    SELECT
        -- Natural key (unpadded to match MAO PKs)
        NULLIF(LTRIM(zpay_id::VARCHAR, '0'), '') AS payment_transaction_pk,
        NULLIF(TRIM(zsourcedb::VARCHAR), '') AS brand_id,
        NULLIF(LTRIM(zorh_id::VARCHAR, '0'), '') AS order_pk,
        CAST(NULL AS VARCHAR) AS order_id,
        CAST(NULL AS VARCHAR) AS payment_method_pk,
        CAST(NULL AS VARCHAR) AS payment_header_pk,

        -- Attributes (already BW-shaped on T_)
        NULLIF(TRIM(zccdbrand::VARCHAR), '') AS card_type,
        NULLIF(TRIM(zpaytype::VARCHAR), '') AS payment_type,
        NULLIF(TRIM(zpy_grp::VARCHAR), '') AS payment_group,
        NULLIF(TRIM(zstate_cd::VARCHAR), '') AS payment_state_code,
        NULLIF(TRIM(zcct_cd::VARCHAR), '') AS payment_close_result_code,
        NULLIF(TRIM(ztxn_tycd::VARCHAR), '') AS transaction_type,
        CAST(NULL AS VARCHAR) AS payment_response_status,
        CAST(NULL AS VARCHAR) AS status,

        -- Measures / dates
        TRY_TO_NUMBER(amount::VARCHAR, 18, 2) AS processed_amount,
        COALESCE(
            TRY_TO_DATE(zpay_dt::VARCHAR, 'YYYYMMDD'),
            TRY_TO_DATE(zpay_dt::VARCHAR)
        ) AS payment_date,
        COALESCE(
            TRY_TO_DATE(zcreatdt::VARCHAR, 'YYYYMMDD'),
            TRY_TO_DATE(zcreatdt::VARCHAR)
        ) AS create_date,
        COALESCE(NULLIF(TRIM(currency::VARCHAR), ''), 'USD') AS currency_code,

        update_ts AS updated_at
    FROM source

),

deduped AS (

    SELECT *
    FROM renamed
    WHERE payment_transaction_pk IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY payment_transaction_pk, brand_id
        ORDER BY updated_at DESC NULLS LAST
    ) = 1

),

final AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'payment_transaction_pk',
            'brand_id'
        ]) }} AS payment_transaction_key,
        payment_transaction_pk,
        brand_id,
        order_pk,
        order_id,
        payment_method_pk,
        payment_header_pk,
        card_type,
        payment_type,
        payment_group,
        payment_state_code,
        payment_close_result_code,
        transaction_type,
        payment_response_status,
        status,
        processed_amount,
        payment_date,
        create_date,
        currency_code,
        updated_at
    FROM deduped

)

SELECT * FROM final
