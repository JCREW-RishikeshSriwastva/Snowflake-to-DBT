{{
    config(
        materialized='incremental',
        unique_key='payment_transaction_key',
        incremental_strategy='merge',
        merge_exclude_columns=['created_at'],
        on_schema_change='sync_all_columns'
    )
}}

{#
    fact_direct_sales_receipts — Direct (MAO / OMS) payment receipts fact.

    Rebuilds EDW.ANALYTICS.T_PAYMENT_ALL (BW ADSO /BIC/ZADSO_19A2).
    Peer of fact_retail_sales_receipts (POS / S120).

    Grain: 1 row per (payment_transaction_pk, brand_id).
    MAO decode logic lives in int_sales__calculate_direct_receipts.

    First build / full refresh: MAO ∪ legacy T_ rows whose payment_transaction_pk is not in MAO.
    Incremental: MAO merge only, on updated_at.
#}

WITH mao AS (

    SELECT
        payment_transaction_key,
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
        updated_at,
        'mao' AS row_source
    FROM {{ ref('int_sales__calculate_direct_receipts') }}
    {% if is_incremental() %}
    WHERE updated_at > (
        SELECT COALESCE(MAX(updated_at), '1900-01-01'::TIMESTAMP_NTZ)
        FROM {{ this }}
        WHERE row_source = 'mao'
    )
    {% endif %}

),

legacy AS (

    SELECT
        payment_transaction_key,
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
        updated_at,
        't_payment_all' AS row_source
    FROM {{ ref('stg_edw__t_payment_all') }} AS legacy
    WHERE NOT EXISTS (
        SELECT 1
        FROM mao
        WHERE mao.payment_transaction_pk = legacy.payment_transaction_pk
    )

),

combined AS (

    SELECT * FROM mao

    {% if not is_incremental() %}
    UNION ALL
    SELECT * FROM legacy
    {% endif %}

)

SELECT
    payment_transaction_key,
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
    row_source,
    CURRENT_TIMESTAMP() AS created_at,
    updated_at
FROM combined
