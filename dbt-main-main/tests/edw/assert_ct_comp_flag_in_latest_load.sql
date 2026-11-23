{{
    config(severity='error')
}}

/*
    Asserts that at least one comp flag value ('CT_COMP_FLAG' or 'CT_COMP_FLAG_STORED')
    appears in POINT_OF_VIEW data loaded within the last 14 days.

    Both values are valid and map to is_comp_flag = TRUE in int_store__hyperion_store_comp_pivoted.
    This test catches a future silent rename where neither known value appears in new loads.

    If this test fails:
      1. Query stg_hyperion__store_comp for the last 14 days and inspect
         SPLIT_PART(point_of_view, ',', 6) to see what value has replaced the known flags.
      2. Confirm with the Hyperion team whether the change was intentional before
         updating int_store__hyperion_store_comp_pivoted to handle the new value.

    NOTE: The 14-day window is intentionally wider than a single batch to avoid
    false positives on days where no comp-flagged stores happen to load.
    Passes silently if no data has been loaded in the last 14 days.
*/

WITH recent_loads AS (
    SELECT SPLIT_PART(point_of_view, ',', 6) AS flag_segment
    FROM {{ ref('stg_hyperion__store_comp') }}
    WHERE update_ts >= DATEADD('day', -14, CURRENT_TIMESTAMP)
)

SELECT 1
FROM recent_loads
HAVING COUNT(*) > 0
   AND SUM(CASE WHEN flag_segment IN ('CT_COMP_FLAG', 'CT_COMP_FLAG_STORED') THEN 1 ELSE 0 END) = 0
