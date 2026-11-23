WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('workday', 'store_director_roster_info')) }}
    FROM {{ source('workday', 'store_director_roster_info') }}
    -- RAW keeps every nightly S3 file plus ~21M historical rows with null ingested_date.
    -- Staging is the current roster only: the latest ingested_date (one file per night).
    WHERE ingested_date = (
        SELECT MAX(ingested_date)
        FROM {{ source('workday', 'store_director_roster_info') }}
    )

),

renamed AS (

    SELECT
        employee_id,
        first_name,
        last_name,
        store_number,
        store,
        district,
        region,
        brand,
        TRY_TO_DATE(original_hire_date, 'YYYY-MM-DD') AS original_hire_date,
        TRY_TO_DATE(hire_date, 'YYYY-MM-DD') AS hire_date,
        time_type,
        position_name,
        associate_type,
        job_profile,
        job_family,
        email_primary_work,
        employee_status,
        TRY_TO_DATE(terminate_date, 'YYYY-MM-DD') AS terminate_date
    FROM source

)

SELECT * FROM renamed
