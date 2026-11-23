WITH unioned_transactions AS (
    {{ dbt_utils.union_relations(
        relations=[ref('int_intraday__aggregate_jcr_traffic'), ref('int_intraday__aggregate_regular_transactions'), ref('int_intraday__aggregate_ss_orders')],
        source_column_name='row_type',
        column_override={"TRAFFIC_IN": "NUMBER(18,0)", "TRAFFIC_OUT": "NUMBER(18,0)"}
    ) }}
),

cleaned_transactions AS (
    SELECT
        store_number,
        calendar_day,
        calendar_day_est,
        sale_hour,
        sale_hour_est,
        COALESCE(traffic_in, 0) AS traffic_in,
        COALESCE(traffic_out, 0) AS traffic_out,
        COALESCE(transaction_count, 0) AS transaction_count,
        COALESCE(units, 0) AS units, 
        COALESCE(net_amount, 0) AS net_amount,
        COALESCE(retail_cost, 0) AS retail_cost,
        COALESCE(sale_type, '') AS sale_type,
        COALESCE(new_transactions, 0) AS new_transactions
    FROM unioned_transactions
),

final AS (
    SELECT
        store_number,
        calendar_day,
        calendar_day_est,
        sale_type,
        SUM(transaction_count) AS number_of_transactions,
        SUM(units) AS units,
        IFF(sale_hour = '00', '24', sale_hour) AS sale_hour,
        IFF(sale_hour_est = '00', '24', sale_hour_est) AS sale_hour_est,
        SUM(net_amount) AS net_amount,
        SUM(traffic_in) AS traffic_in,
        SUM(traffic_out) AS traffic_out,
        SUM(new_transactions) AS new_transactions,
        SUM(retail_cost) AS retail_cost
    FROM cleaned_transactions
    WHERE calendar_day >= DATEADD(DAY, -1, CURRENT_DATE())
    GROUP BY
        store_number,
        calendar_day,
        calendar_day_est,
        IFF(sale_hour = '00', '24', sale_hour),
        IFF(sale_hour_est = '00', '24', sale_hour_est),
        sale_type
),

with_report_times AS (
    SELECT
        f.store_number,
        f.calendar_day,
        f.calendar_day_est,
        f.sale_type,
        f.number_of_transactions,
        f.units,
        f.sale_hour,
        f.sale_hour_est,
        f.net_amount,
        f.traffic_in,
        f.traffic_out,
        f.new_transactions,
        COALESCE(retail_cost, 0) AS retail_cost,
        CASE
            WHEN f.calendar_day < f.calendar_day_est THEN f.calendar_day
            ELSE f.calendar_day_est
        END AS calendar_day_smushed,
        CASE
            WHEN f.calendar_day < f.calendar_day_est THEN '23'
            ELSE f.sale_hour_est
        END AS sale_hour_smushed,
        current_timestamp() AS updated_at
    FROM final f
)

SELECT *
FROM with_report_times