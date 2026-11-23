WITH regular_transactions AS (
    SELECT 
        store_number,
        calendar_day,
        calendar_day_est,
        sale_hour,
        sale_hour_est,
        return_flag,
        transaction_sequence,
        workstation_id,
        adjusted_quantity,
        adjusted_amount,
        retail_cost
    FROM {{ ref("int_intraday__join_transaction_line_item_tables")}}
    WHERE end_datetime >= DATEADD(DAY, -1, CURRENT_DATE)
        AND void_flag = False
        AND transaction_status_code = 'COMPLETE'
        AND transaction_type_code = 'RETAIL_SALE'
        AND sale_line_item_type_code IN ('SALE', 'SHIP_SALE', 'SEND_SALE')
        AND merchandise_level_3 <> 'ZSERV'
        AND voided_transaction_sequence IS NULL
        AND original_store_number <> '100' 
),

aggregated AS (
    SELECT
        store_number,
        calendar_day,
        calendar_day_est,
        sale_hour,
        sale_hour_est,
        COUNT(DISTINCT CASE WHEN return_flag = False THEN transaction_sequence || workstation_id END) AS transaction_count,
        SUM(adjusted_quantity) AS units,
        SUM(adjusted_amount) AS net_amount,
        SUM(retail_cost) AS retail_cost
    FROM regular_transactions
    GROUP BY
        store_number,
        calendar_day,
        calendar_day_est,
        sale_hour,
        sale_hour_est   
)

SELECT * FROM aggregated
