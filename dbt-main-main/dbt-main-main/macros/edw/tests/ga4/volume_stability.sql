{% test volume_stability(model) %}

WITH base_ref AS (
    SELECT event_date, COUNT(*) AS row_count
    FROM {{ ref('stg_ga4__analytics_jc') }}
    WHERE event_date >= CURRENT_DATE - 7 --taking row counts for last 7 days from ga model
    GROUP BY ALL
),

calc_avg_and_sd AS (
    SELECT 
        AVG(row_count) AS avg_of_count, --calculate average row count of 7 days
        STDDEV_SAMP(row_count) AS sd_of_count --calculate how much the row counts deviate, in general
    FROM base_ref
),

current_ref AS (
    SELECT *
    FROM base_ref
    WHERE event_date = CURRENT_DATE - 2 --checking for data with event_date = n-2 as we have day lag between BQ and SF
)

SELECT
    *
FROM 
current_ref c, 
calc_avg_and_sd cal
--give event_date and its count as output if the count is more/less than the average by a margin of equal to or more than thrice of standard deviation
WHERE (
    (ABS(c.row_count - cal.avg_of_count) > (3 * cal.sd_of_count)) 
  
   -- OR 
   -- (cal.avg_of_count - cal.avg_of_count) < (2 * cal.sd_of_count)
    )

{% endtest %}