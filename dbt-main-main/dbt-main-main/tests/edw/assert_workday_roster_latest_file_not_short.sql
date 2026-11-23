{{
    config(severity='error')
}}

/*
    Guards snapshot hard_deletes=invalidate: a short latest file would close
    every missing employee as a leaver, and the next full file would insert
    them as new rows instead of reopening the old ones.

    Compares the staged latest-file row count to the previous ingested_date
    file. Daily volume has been stable (~20-40 row growth on ~38k). A drop of
    more than 2% is treated as a broken extract.

    Passes when there is no previous dated file (first load).
*/

WITH latest AS (
    SELECT COUNT(*) AS row_count
    FROM {{ ref('stg_workday__store_director_roster_info') }}
),

previous AS (
    SELECT COUNT(*) AS row_count
    FROM {{ source('workday', 'store_director_roster_info') }}
    WHERE ingested_date = (
        SELECT MAX(ingested_date)
        FROM {{ source('workday', 'store_director_roster_info') }}
        WHERE ingested_date < (
            SELECT MAX(ingested_date)
            FROM {{ source('workday', 'store_director_roster_info') }}
        )
    )
)

SELECT
    latest.row_count AS latest_row_count,
    previous.row_count AS previous_row_count
FROM latest
CROSS JOIN previous
WHERE previous.row_count > 0
  AND latest.row_count < previous.row_count * 0.98
