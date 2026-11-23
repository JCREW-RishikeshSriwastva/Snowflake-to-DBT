/*
    Purpose: Consumer-facing Dayforce punch / time-entry fact.
    Grain: one row per store_number + punch start/end date+time + period_type + employee_number.
    Replaces EDW.ANALYTICS.T_DAYFORCE (passthrough mart t_dayforce).
    Store attributes come from int_dayforce__time_entry.
*/

WITH time_entry AS (

    SELECT *
    FROM {{ ref('int_dayforce__time_entry') }}

)

SELECT
    time_entry.*,
    CURRENT_TIMESTAMP() AS updated_at
FROM time_entry
