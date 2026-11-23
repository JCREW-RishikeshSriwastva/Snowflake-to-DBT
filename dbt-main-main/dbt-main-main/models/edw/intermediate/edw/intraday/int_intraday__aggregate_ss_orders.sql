WITH get_sale_type AS (
    SELECT
        store_number,
        sale_type_code,
        calendar_day,
        calendar_day_est,
        sale_hour,
        sale_hour_est,
        transaction_sequence,
        workstation_id,
        COUNT(DISTINCT sale_type_code) OVER (PARTITION BY store_number || '<>' || end_datetime || '<>' || transaction_sequence || workstation_id) AS v_count,
        COUNT(DISTINCT r_p_flag) OVER (PARTITION BY store_number || '<>' || end_datetime || '<>' || transaction_sequence || workstation_id) AS v_sum_unit,
        CASE
            WHEN sale_type_code = 'IN_STORE' AND v_count = 1 THEN '12' -- 'IP'
            WHEN sale_type_code = 'IN_STORE' AND v_count = 2 AND v_sum_unit = 2 THEN '11' -- 'MIX'
            WHEN sale_type_code = 'SS_ORDER' AND v_count = 2 AND v_sum_unit = 2 THEN '11' -- 'MIX'
            WHEN sale_type_code = 'IN_STORE' AND v_count = 2 AND v_sum_unit = 1 THEN '10' -- 'SS'
            WHEN sale_type_code = 'SS_ORDER' AND v_count = 2 AND v_sum_unit = 1 THEN '10' -- 'SS'
            WHEN sale_type_code = 'SS_ORDER' AND v_count = 1 THEN '10' -- 'SS'
        END AS sale_type,
        CASE
            WHEN return_flag = False THEN transaction_sequence || workstation_id
        END AS new_transaction_identifier
    FROM {{ ref("int_intraday__join_transaction_line_item_tables") }}
    WHERE end_datetime >= DATEADD(DAY, -1, CURRENT_DATE) -- default tz is Pacific Time
        AND void_flag = False
        AND transaction_status_code = 'COMPLETE'
        AND merchandise_level_3 <> 'ZSERV'
        AND voided_transaction_sequence IS Null
        AND COALESCE(original_store_number, '000') <> '100'
)

SELECT
    store_number,
    calendar_day,
    calendar_day_est,
    sale_hour,
    sale_hour_est,
    sale_type,
    COUNT(DISTINCT new_transaction_identifier) AS new_transactions
FROM get_sale_type
GROUP BY
    sale_type,
    store_number,
    calendar_day,
    calendar_day_est,
    sale_hour,
    sale_hour_est
