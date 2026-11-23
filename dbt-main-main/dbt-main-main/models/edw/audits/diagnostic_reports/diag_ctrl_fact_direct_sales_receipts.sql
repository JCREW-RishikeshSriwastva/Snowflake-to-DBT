{{
    config(
        materialized='view',
        enabled=false
    )
}}

/*
    Diagnostic companion to ctrl_fact_direct_sales_receipts.

    Usage in the dbt Cloud IDE:
      Preview as-is → Report 4: high-level summary (Matches / Mismatches / In old not new / Not in old in new)

      Swap the final SELECT to one of the lines below for other reports:

        select * from diag_per_pk
            Report 1 — one row per failing pk; status label + mismatch_detail object
            containing only the columns that differ: { "col": { "A": old, "B": new }, ... }

        select * from diag_per_column
            Report 2 — one row per column; count_pk_mismatches and count_is_only_mismatch
            (how many pks fail on this column alone), ordered by count desc

        select * from diag_column_detail where column_name = '<col>'
            Report 3 — old_state_value vs. new_state_value for a specific column,
            one row per pk that mismatches on that column

    When diagnosing a production failure, enable dbt Cloud defer so that ref() resolves
    to production artifacts if upstream models have not been built in your dev schema.

    Old = EDW.ANALYTICS.T_PAYMENT_ALL (Alpha pad stripped in ctrl only;
          split-tender rows summed to the transaction, so a dropped leg in
          the mart surfaces as a processed_amount mismatch).
    New = fact_direct_sales_receipts, with brand_id F mapped to J (ctrl-only)
          because BW tagged Factory as J.
    card_type: old-side ZCCDBRAND codes mapped to MAO names (ctrl-only).
    PK = payment_transaction_key = hash(payment_transaction_pk, brand_id).
    Window and scope match ctrl: last 30 days of payment_date; only orders with a
    settlement (BIL) at any date, on both sides.

    Rows excluded by the scope, per side and day (run ad hoc; a jump means the
    scope rule no longer holds):

        with settled as (select distinct order_pk from <fact> where payment_state_code = 'BIL')
        select 'new' as side, payment_date, count(*) from <fact>
        where order_pk not in (select order_pk from settled) group by 1, 2
        union all
        select 'old', try_to_date(zpay_dt::varchar, 'YYYYMMDD'), count(*) from edw.analytics.t_payment_all
        where nullif(ltrim(zorh_id::varchar, '0'), '') not in (select order_pk from settled) group by 1, 2
        order by 2, 1;
*/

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
    ctrl_diagnostics(
        a_query=old_fact_direct_sales_receipts,
        b_query=new_fact_direct_sales_receipts,
        primary_key='payment_transaction_key',
        columns=[
            'payment_transaction_pk',
            'brand_id',
            'order_pk',
            'card_type',
            'payment_group',
            'payment_state_code',
            'payment_close_result_code',
            'processed_amount',
            'payment_date',
            'currency_code'
        ]
    )
}}
