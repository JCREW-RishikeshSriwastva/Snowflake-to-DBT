{{ config(
    materialized='table',
    enabled=false
) }}

WITH

stg_posp__trl_sale_lineitm_source AS (
    SELECT
        store_number,
        return_flag,
        line_item_id,
        item_id,
        organization_id,
        transaction_id
    FROM {{ ref('stg_posp__trl_sale_lineitm') }}
    WHERE
        sale_line_item_type_code IN ('SALE', 'SHIP_SALE')
        AND original_store_number <> '100'
),
stg_posp__itm_item_source AS (
    SELECT
        item_id,
        organization_id
    FROM {{ ref('stg_posp__itm_item') }}
    WHERE merchandise_level_4 <> 'ZSERVIC'
),
stg_posp__trl_rtrans_lineitm_source AS (
    SELECT
        void_flag,
        line_item_id
    FROM {{ ref('stg_posp__trl_rtrans_lineitm') }}
    WHERE void_flag = false
),
stg_posp__trn_post_void_trans_source AS (
    SELECT
        voided_transaction_id,
        transaction_sequence
    FROM {{ ref('stg_posp__trn_post_void_trans') }}
),
posp__trn_trans AS (
    SELECT
        calendar_day ,
        transaction_id,
        transaction_sequence, 
        workstation_id
    FROM {{ ref('stg_posp__trn_trans') }}
WHERE 
    (calendar_day BETWEEN DATEADD('day', -1, CURRENT_DATE()) AND CURRENT_DATE())
        AND transaction_status_code = 'COMPLETE'
        AND transaction_type_code = 'RETAIL_SALE'
),
cust_info AS (
    SELECT 
        transaction_id,
        customer_flag
    FROM {{ ref('int_cust_transaction__join_customer_affiliation')}}
    ),

-- Main CTE that drives our final aggregation:
cust_tran_cte AS (
    SELECT
        CAST(sl.store_number AS VARCHAR) AS store_number,
        tr.calendar_day,
        cust_info.customer_flag,
        NULLIF(
            COUNT(
                DISTINCT CASE
                    WHEN sl.return_flag = false THEN CONCAT(tr.transaction_sequence, tr.workstation_id)
                END
            ), 0
        ) AS transaction_count
    FROM stg_posp__trl_sale_lineitm_source AS sl
    INNER JOIN stg_posp__itm_item_source AS itm
        ON  sl.item_id           = itm.item_id
        AND sl.organization_id   = itm.organization_id
    INNER JOIN posp__trn_trans AS tr
        ON  sl.transaction_id   = tr.transaction_id
    INNER JOIN stg_posp__trl_rtrans_lineitm_source AS rtl
        ON  sl.line_item_id = rtl.line_item_id
    LEFT JOIN cust_info
        ON sl.transaction_id = cust_info.transaction_id
    LEFT JOIN stg_posp__trn_post_void_trans_source AS void
        ON  tr.transaction_id   = void.voided_transaction_id
    WHERE void.transaction_sequence IS NULL
    GROUP BY ALL
)

SELECT
    store_number ,
     calendar_day,
    SUM(CASE WHEN customer_flag is not null THEN transaction_count ELSE 0 END) AS email_capture_transactions,
    SUM(transaction_count) AS total_transactions
FROM cust_tran_cte
WHERE transaction_count IS NOT NULL
GROUP BY ALL