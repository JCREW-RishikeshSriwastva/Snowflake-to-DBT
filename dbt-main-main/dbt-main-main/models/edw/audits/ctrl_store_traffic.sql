{{
    config(
        materialized='view'
    )
}}

WITH old_store_traffic AS (
    SELECT
        plant AS old_store_number,
        DATE(calday, 'YYYYMMDD') AS old_start_date,
        sum(ztra_pos1) AS old_traffic_in_sum,
        sum(ztra_pos) AS old_traffic_out_sum
    FROM edw.analytics.t_traffic
    WHERE distr_chan in ('R3','R6','F4')
    --AND DATE(LEFT(REQTSN,8), 'YYYYMMDD') - DATE(calday, 'YYYYMMDD') <8
    GROUP BY old_store_number, old_start_date
    HAVING old_traffic_out_sum <>0 -- to ignore rows with zero traffic counts in t_traffic
),

new_store_traffic AS (
    SELECT
        store_number AS new_store_number,
        start_date AS new_start_date,
        sum(traffic_in) AS new_traffic_in_sum,
        sum(traffic_out) AS new_traffic_out_sum
        
    FROM {{ ref('store_traffic') }}
    GROUP BY new_store_number, new_start_date
)

SELECT *
FROM old_store_traffic AS o
FULL OUTER JOIN new_store_traffic AS n
    ON o.old_store_number = n.new_store_number
    AND o.old_start_date = n.new_start_date
WHERE 
   n.new_store_number IS NULL
-- acceptable variance
OR abs(o.old_traffic_in_sum - n.new_traffic_in_sum) > 10
OR abs(o.old_traffic_out_sum - n.new_traffic_out_sum) > 10
order by old_start_date asc
