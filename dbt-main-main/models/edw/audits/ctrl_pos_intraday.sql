{{
    config(
        materialized='view'
    )
}}
WITH legacy_raw AS (
    -- the t_pos_intraday table isn't kept at the same grain as the reconstructed query
    SELECT
        i.plant,
        i.calday,
        i.rt_salhour,
        SUM(i.rpa_tcmatr) AS no_of_transactions,
        SUM(i.rpa_sat) AS sales,
        SUM(i.rpa_rlq) AS qty
    FROM edw.analytics.t_pos_intraday i
    WHERE i.calday = TO_CHAR(DATEADD(DAY, -1, CURRENT_DATE()), 'YYYYMMDD')
       -- AND plant = '540'
    GROUP BY i.plant, i.calday, i.rt_salhour
    ORDER BY i.plant, i.calday, i.rt_salhour
),

legacy AS (
    SELECT
        i.plant,
        i.calday,
        i.rt_salhour,
        i.no_of_transactions,
        i.sales,
        i.qty,
        rc.retailcost AS retail_cost
    FROM legacy_raw i
    LEFT JOIN edw.analytics.t_rpa_c01 rc
        ON rc.calday = i.calday
            AND rc.plant = i.plant
            AND rc.rt_salhour = i.rt_salhour
),

new_intraday AS (
    SELECT
        store_number,
        calendar_day,
        sale_hour,
        SUM(number_of_transactions) AS no_of_transactions,
        SUM(net_amount) AS sales,
        SUM(units) AS quantity,
        SUM(retail_cost) AS retail_cost
    FROM {{ ref("pos_intraday") }}
    WHERE calendar_day = DATEADD(DAY, -1, CURRENT_DATE())
       -- AND store_number = 540
    GROUP BY store_number, calendar_day, sale_hour
)

SELECT
    v1.plant AS store_number,
    v1.calday AS legacy_calday,
    v2.calendar_day AS new_calendar_day,
    v1.rt_salhour AS legacy_sale_hour,
    v2.sale_hour AS new_sale_hour,
    v1.sales AS legacy_sales,
    v2.sales AS new_sales,
    v1.retail_cost AS legacy_retail_cost,
    v2.retail_cost AS new_retail_cost,
    v1.qty AS legacy_quantity,
    v2.quantity AS new_quantity,
    v1.no_of_transactions AS legacy_transactions,
    v2.no_of_transactions AS new_transactions
FROM legacy AS v1
FULL OUTER JOIN new_intraday AS v2
    ON (TO_NUMBER(v1.plant) = v2.store_number)
        AND TO_DATE(v1.calday, 'YYYYMMDD') = v2.calendar_day
        AND v1.rt_salhour = v2.sale_hour
WHERE v1.sales <> v2.sales
    OR v1.qty <> v2.quantity
    OR v1.no_of_transactions <> v2.no_of_transactions
    OR v1.retail_cost <> v2.retail_cost
    OR v2.sale_hour IS NULL
