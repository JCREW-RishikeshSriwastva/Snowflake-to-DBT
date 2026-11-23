{{
    config(severity='error')
}}

/*
    Fails when a non-empty RAW terminate_date on the latest Workday file does
    not parse as YYYY-MM-DD. Staging uses TRY_TO_DATE, which returns NULL
    instead of failing; withdrawn_associates_flag then treats leavers as active.

    If this test fails:
      1. Inspect the returned employee_id / raw_terminate_date values.
      2. Confirm the new format with Workday/HR before changing TRY_TO_DATE.
*/

SELECT
    src.employee_id,
    src.terminate_date AS raw_terminate_date,
    stg.terminate_date AS parsed_terminate_date
FROM {{ source('workday', 'store_director_roster_info') }} AS src
INNER JOIN {{ ref('stg_workday__store_director_roster_info') }} AS stg
    ON src.employee_id = stg.employee_id
WHERE src.ingested_date = (
    SELECT MAX(ingested_date)
    FROM {{ source('workday', 'store_director_roster_info') }}
)
  AND src.terminate_date IS NOT NULL
  AND TRIM(src.terminate_date) <> ''
  AND stg.terminate_date IS NULL
